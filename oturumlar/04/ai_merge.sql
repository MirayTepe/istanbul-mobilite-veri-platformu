-- Oturum 4 | AI'ın MERGE'ü
-- AI asistanının yazdığı MERGE INTO lake.silver.trafik_ai ifadesi bu satırların altına yapıştırılır.
-- Dosya kaydedilir (Ctrl+S) ve test dosyası çalışır: .read oturumlar/04/b3_ai_testi.sql
MERGE INTO lake.silver.trafik_ai AS h
USING (
    SELECT *
    FROM trafik_api
    QUALIFY row_number() OVER (
        PARTITION BY DATE_TIME, GEOHASH
        ORDER BY _cekim_zamani DESC
    ) = 1
) AS k
ON h.DATE_TIME = k.DATE_TIME AND h.GEOHASH = k.GEOHASH
WHEN MATCHED AND k._cekim_zamani > h._cekim_zamani THEN UPDATE BY NAME
WHEN NOT MATCHED THEN INSERT BY NAME;

