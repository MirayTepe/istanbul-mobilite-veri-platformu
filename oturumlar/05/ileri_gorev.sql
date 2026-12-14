SELECT
    u.transition_hour AS saat,
    SUM(u.number_of_passage) AS toplam_yolculuk
FROM lake.silver.toplu_ulasim u
JOIN lake.gold.dim_tarih t ON CAST(u.transition_date AS DATE) = t.gun
WHERE t.hafta_sonu = true
GROUP BY u.transition_hour
ORDER BY toplam_yolculuk DESC
LIMIT 5;
