-- Oturum 6 | Ödev: bir hafta önceyle karşılaştırma
-- Bu dosyayı siz dolduruyorsunuz. Çalıştırma, terminalde depo kökünden:
--   bash oturumlar/06/spark.sh -f spark/kopru_haftalik.sql
-- Dosya kendi başına çalışır: ikinci kez çalıştığında aynı tabloyu verir.

-- Adım 1. lake.gold.kopru_haftalik tablosu
-- Kaynak: lake.gold.kopru_saatlik. Her köprü, gün ve saat için bir satır. Kolonlar:
--   kopru, tarih, saat, ort_arac  kaynak tablodaki gibi
--   gecen_hafta                   aynı köprüde, 7 gün önce, aynı saatteki ort_arac
--   fark                          ort_arac - gecen_hafta, bir ondalıkla
-- 7 gün önceki satırı olmayan satırlar tabloya girmez.
CREATE OR REPLACE TABLE lake.gold.kopru_haftalik
USING iceberg
AS
SELECT
    b.kopru,
    b.tarih,
    b.saat,
    b.ort_arac,
    g.ort_arac AS gecen_hafta,
    ROUND(b.ort_arac - g.ort_arac, 1) AS fark
FROM lake.gold.kopru_saatlik b
JOIN lake.gold.kopru_saatlik g
    ON b.kopru = g.kopru
    AND b.saat = g.saat
    AND b.tarih = date_add(g.tarih, 7);

-- Adım 2. Bakım ekibinin sorusu: gece 03.00'te trafiği haftadan haftaya en çok oynayan köprü
-- Her köprü için saat 3 satırlarında fark'ın mutlak değerinin ortalaması (abs), büyükten küçüğe.
SELECT
    kopru,
    ROUND(AVG(ABS(fark)), 2) AS ort_mutlak_fark
FROM lake.gold.kopru_haftalik
WHERE saat = 3
GROUP BY kopru
ORDER BY ort_mutlak_fark DESC;

-- Performans notu. Her sorunun altındaki Cevap satırını doldurun; satırlar -- ile başlar.
-- 1. Spark Adım 1'deki join için hangi stratejiyi seçti? Planın hangi satırında gördünüz, neden bu stratejiyi seçti?
-- Cevap: Spark BroadcastHashJoin stratejisini seçti. Fiziksel plandaki BroadcastHashJoin satırında gördüm. Kaynak tablo (lake.gold.kopru_saatlik) 207.3 KB boyutunda olup 10 MB'lık autoBroadcastJoinThreshold eşiğinin çok altında olduğu için shuffle maliyeti oluşturmadan broadcast edildi.
-- 2. lake.gold.kopru_haftalik kaç dosyadan oluşuyor? Bu tabloya partition ekler miydiniz? Neden?
-- Cevap: Tablo 1 dosyadan oluşuyor. Bu tabloya partition eklemezdim; çünkü tablo toplamda birkaç yüz KB boyutunda ve tek bir dosyaya rahatlıkla sığıyor. Partition eklemek küçük dosya sorununa (small file problem) yol açarak dosya açma maliyetini artırır ve sorguları yavaşlatır.
-- 3. Adım 2'nin sonucuna göre bakım ekibi geçen haftanın gece trafiğine hangi köprüde en az güvenebilir?
-- Cevap: Yavuz Sultan Selim Köprüsü (saat 03.00'te ortalama mutlak fark 13.11 araç ile haftadan haftaya en çok oynayan köprü olduğu için en az bu köprüde güvenebilir).
