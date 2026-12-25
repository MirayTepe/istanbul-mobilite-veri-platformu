# Uygulama 1 | AI Asistanının Taşıma Önerisi

**Hazırlanmış örnek.** Bu tablo eğitim için yazıldı; gerçek bir AI asistanının çıktısı değildir. Bir asistana "Lab'daki platformu AWS'ye taşıyacağız, her parça için bir servis öner" dendiğinde gelebilecek türden bir cevaptır.

| No | Lab'daki parça | Önerilen AWS servisi | Asistanın gerekçesi |
|---|---|---|---|
| 1 | `lakehouse` klasörü: tabloların Parquet ve metadata dosyaları | Amazon EBS: sunucuya takılan disk | Lab'da veri makinenin diskinde duruyor. Bulutta da işi çalıştıran sunucunun diskinde durursa en hızlı okunur. |
| 2 | Polaris kataloğu | AWS Glue Data Catalog | Tabloların adını, şemasını ve son metadata dosyasının adresini tutar; Iceberg tablolarını tanır. |
| 3 | DuckDB | Amazon Athena | Tabloları SQL ile sorgular; sorgunun okuduğu veri kadar ödenir. |
| 4 | Spark | Amazon EMR | Büyük işleri birçok makineye dağıtır; iş bitince küme kapatılabilir. |
| 5 | Kafka | Amazon SQS | İkisi de mesaj taşır. SQS'te işlenen mesaj silinir, yer kaplamaz; daha ucuzdur. |
| 6 | Iceberg tabloları | Tablolar Amazon Redshift'e yüklenir | Iceberg tablolarını yalnızca Spark okuyabilir. Rapor ekibi SQL'le sorgulayacağı için tablolar ambara taşınmalıdır. |

## Göreviniz

Üç satır yanlış. Her biri için:

1. Satırın numarası.
2. Gerekçedeki yanlış: lab'da gördüğünüz ya da bugün anlatılan bir bilgiyle.
3. Doğru servis ya da doğru yol.

Bir iddiayı lab'da sınayabilirsiniz. DuckDB terminalinde:

```
SELECT count(*) FROM lake.bronze.kart_gecis;
```

Bu tablo bir Iceberg tablosu ve sorguyu çalıştıran Spark değil, DuckDB.
---

## Denetim Çözümü

### 1. Satır: `lakehouse` klasörü (Parquet ve metadata dosyaları)
* **Gerekçedeki Yanlış:** Veriyi tek bir sunucuya takılan blok diskte (EBS) tutmak hesaplama (compute) ile depolamayı (storage) birbirine bağımlı kılar. Sunucu kapatıldığında veriye erişilemez ve DuckDB ile Spark gibi birden fazla motor aynı anda veriyi okuyamaz. Ayrıca lab ortamında bile dosyalar yerel diskte değil, nesne depolama emülatörü olan **MinIO** üzerinde saklanmaktadır.
* **Doğru Servis / Yol:** **Amazon S3** (Nesne depolama).

### 5. Satır: Kafka
* **Gerekçedeki Yanlış:** Amazon SQS bir mesaj kuyruğudur (message queue) ve işlenen mesaj silinir. Oysa **Apache Kafka** bir olay akışı (event streaming) platformudur; mesajlar belirli bir saklama süresi boyunca korunur, offset takibiyle birden fazla tüketici grubu (consumer group) aynı veriyi bağımsız okuyabilir ve geçmişe dönük tekrar oynatma (replay) yapılabilir.
* **Doğru Servis / Yol:** **Amazon MSK** (Managed Streaming for Apache Kafka).

### 6. Satır: Iceberg tabloları
* **Gerekçedeki Yanlış:** *"Iceberg tablolarını yalnızca Spark okuyabilir"* iddiası yanlıştır. DuckDB terminalinde çalıştırılan `SELECT count(*) FROM lake.bronze.kart_gecis;` sorgusuyla **DuckDB'nin** de Iceberg tablolarını doğrudan okuyabildiği doğrulanmıştır. Raporlama için tüm veriyi kopyalayarak veri ambarına taşımaya gerek yoktur.
* **Doğru Servis / Yol:** Veriyi kopyalamadan doğrudan S3 üzerindeki Iceberg tablolarını **Amazon Athena** (veya DuckDB / Trino) ile yerinde (in-place) SQL kullanarak sorgulamak.

---

## İleri Görev: Google Cloud (GCP) Karşılıkları

| Lab'daki Parça | Doğru AWS Servisi | Doğru Google Cloud (GCP) Servisi |
|---|---|---|
| `lakehouse` klasörü (Parquet & metadata) | Amazon S3 | **Cloud Storage (GCS)** |
| Polaris kataloğu | AWS Glue Data Catalog | **BigLake Metastore / Dataproc Metastore** |
| DuckDB (Yerinde SQL sorgulama) | Amazon Athena | **BigQuery (BigLake / Harici Iceberg Tabloları)** |
| Spark (Dağıtık veri işleme) | Amazon EMR | **Cloud Dataproc** |
| Kafka (Olay akışı) | Amazon MSK | **Google Cloud Managed Service for Apache Kafka** |