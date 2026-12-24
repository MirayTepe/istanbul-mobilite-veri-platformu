# Oturum 7: Kafka ve Spark Structured Streaming Çalışma Rehberi

Bu rehber, **İstanbul Mobilite Veri Platformu** projesi kapsamında Apache Kafka üzerinden gelen turnike geçiş verilerinin Spark Structured Streaming ile işlenmesi, pencereleme (windowing), geç gelen (late) ve mükerrer (duplicate) verilerin yönetimi ile Apache Iceberg tablolarına yazılması adımlarını özetler.

---

## 1. Ortam Kurulumu ve Hazırlık

Oturum dosyalarını indirmek ve Kafka/Spark ortamını hazırlamak için proje kök dizininde aşağıdaki komutu çalıştırın:

```bash
make oturum N=07
```

**Ne yapar?**
- `akis/` ve `oturumlar/07/` dizinlerine ilgili SQL ve betik dosyalarını ekler.
- Kafka üzerinde `turnike` topic'ini oluşturur ve 08:00–08:30 aralığına ait **21.153** başlangıç olayını yükler.

---

## 2. Uygulama 1: Kafka Partition, Anahtar (Key) ve Consumer Group Lag

Mesaj anahtarlarının (`key`) partition dağılımını ve tüketici gruplarının (`consumer group`) okuma ilerlemesini (`offset` / `lag`) gözlemlemek için kullanılır.

```bash
# 1. 'durak' anahtarıyla 12 olay yaz (SISLI -> P0, TAKSIM -> P1, YENIKAPI -> P2)
bash oturumlar/07/olay.sh yaz

# 2. 'operasyon' tüketici grubu ile olayları oku ve offset kaydet
bash oturumlar/07/olay.sh oku

# 3. 'hat' (M2) anahtarıyla 12 olay daha yaz (Tümü tek partition'a gider)
bash oturumlar/07/olay.sh yaz hat

# 4. Tüketici grubunun gecikmesini (LAG) kontrol et
kafka-consumer-groups.sh --bootstrap-server localhost:9092 --describe --group operasyon
```

**Temel Çıkarımlar:**
- Aynı anahtara (`key`) sahip mesajlar her zaman aynı partition'a yönlendirilir.
- `LAG = LOG-END-OFFSET - CURRENT-OFFSET` formülüyle hesaplanır ve henüz işlenmemiş mesaj sayısını gösterir.

---

## 3. Uygulama 2: Olay Zamanı (Event Time) vs. Varış Zamanı (Processing Time)

- **Dosya:** `akis/u7_2_pencere.sql`
- **Çalıştırma Komutu:**
```bash
bash oturumlar/07/akis.sh akis/u7_2_pencere.sql
```

**Gözlem:**
- Bağlantı kopması nedeniyle 08:06–08:09 arasında gerçekleşip sisteme 08:24'te ulaşan **27 Taksim geçişi**:
  - **Olay zamanına (`zaman`)** göre gruplandığında gerçek penceresi olan **08:05** diliminde (**91** geçiş) sayılır.
  - **Varış zamanına (`gelis_zamani`)** göre gruplandığında **08:05** dilimi eksik (**64**), **08:20** dilimi ise şişmiş (**126**) görünür.

---

## 4. Uygulama 3: Geç Gelen ve İki Kez Gelen Geçişler

- **Dosya:** `akis/u7_3_gec.sql`
- **Kural:** `akis.sh` dosyada yalnızca **tek bir SQL sorgusu** ve en sonda **tek bir noktalı virgül (`;`)** bulunmasını zorunlu kılar.

### Adımlar ve Sonuçlar

| Çalıştırma | Sorgu Ayarı | Taksim 08:05 | Şişli 08:05 | Açıklama |
| :--- | :--- | :---: | :---: | :--- |
| **1. Çalıştırma** | `DISTINCT` + `INTERVAL 5 MINUTES` | **64** | **661** | 5 dk bekleme süresi, ~15 dk geciken Taksim verilerini kaçırdı. |
| **2. Çalıştırma** | `DISTINCT` + `INTERVAL 15 MINUTES` | **91** | **661** | Geç veriler yakalandı. Kapanmayan pencereler beklemede olduğu için çıktı 8 satırdan 4 satıra düştü. |
| **3. Çalıştırma** | `DISTINCT` yok + `INTERVAL 15 MINUTES` | **91** | **707** | Ağ hatası nedeniyle çift gelen **46** kayıt Şişli'yi 700 alarm eşiğinin üzerine çıkarıp yanlış alarm üretti. |

### İleri Görev: Çift Gelen Kayıtların Turnikesini Bulma

Spark Structured Streaming `count(DISTINCT ...)` desteklemediği için `olay_id` bazında gruplama yapılır:

```sql
SELECT window(zaman, '5 minutes').start AS pencere,
       durak,
       turnike,
       olay_id,
       count(*) AS gelis_sayisi
FROM (SELECT olay_id, durak, turnike, zaman
      FROM gecisler WATERMARK zaman DELAY OF INTERVAL 15 MINUTES)
GROUP BY window(zaman, '5 minutes'), durak, turnike, olay_id
HAVING count(*) > 1;
```

- **Sonuç:** Tüm çift kayıtların **`SISLI-3`** turnikesinden (08:05 penceresi, 46 olay) kaynaklandığı tespit edildi.

---

## 5. Uygulama 4: Alarm Tablosu ve Exactly-Once (Checkpoint) Mantığı

- **Dosya:** `akis/u7_4_alarm.sql`
- **Hedef Tablo:** `lake.gold.durak_alarm` (Apache Iceberg)

### Düzeltilmiş Sorgu (`WATERMARK` Eklendi)

`INSERT INTO` (`append` modu) kullanıldığında Spark'ın pencereyi ne zaman kapatıp tabloya yazacağını bilmesi için `WATERMARK` zorunludur:

```sql
INSERT INTO lake.gold.durak_alarm
SELECT window(zaman, '5 minutes').start AS pencere,
       durak,
       count(*) AS gecis
FROM (SELECT DISTINCT olay_id, durak, zaman
      FROM gecisler WATERMARK zaman DELAY OF INTERVAL 5 MINUTES)
GROUP BY window(zaman, '5 minutes'), durak
HAVING count(*) >= 700;
```

### Çalıştırma Senaryoları

1. **İlk Çalıştırma (`bash oturumlar/07/akis.sh akis/u7_4_alarm.sql`):**
   - 21.153 olay okundu ve eşiği aşan **5 satır** eklendi.
2. **Yeniden Başlatma (`bash oturumlar/07/akis.sh akis/u7_4_alarm.sql`):**
   - Checkpoint mekanizması sayesinde **0 olay** okundu, **0 satır** eklendi (çift sayım önlendi).
3. **Yeni Olaylarla Devam (`bash oturumlar/07/olay.sh devam && bash oturumlar/07/akis.sh akis/u7_4_alarm.sql`):**
   - 08:30–08:40 aralığındaki **7.660** yeni olay okundu; watermark **08:34:59**'a ilerleyince kapanan 08:20 ve 08:25 pencerelerinden **4 satır** daha eklendi (Toplam: **9 satır**).

---

## 6. DuckDB Üzerinden Iceberg Snapshot Analizi ve Dışa Aktarma

DuckDB CLI (`make sql`) içerisinde Iceberg snapshot geçmişini incelemek ve kaydetmek için:

```sql
-- 1. Snapshot özetini görüntüle
SELECT sequence_number,
       timestamp_ms,
       operation,
       summary['added-records'] AS eklenen_satir,
       summary['total-records'] AS toplam_satir
FROM iceberg_snapshots('lake.gold.durak_alarm')
ORDER BY sequence_number;

-- 2. Sonucu CSV olarak dışa aktar
COPY (
    SELECT sequence_number,
           timestamp_ms,
           operation,
           summary['added-records'] AS eklenen_satir,
           summary['total-records'] AS toplam_satir
    FROM iceberg_snapshots('lake.gold.durak_alarm')
    ORDER BY sequence_number
) TO 'durak_alarm_snapshots.csv' (HEADER, DELIMITER ',');
```
