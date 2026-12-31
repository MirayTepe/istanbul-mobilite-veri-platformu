// yer-tutucu
// Ana sayfanın ilk bölümü: sizin bulgunuz. Bu dosyanın tamamı, AI asistanınızın yazdığı kodla değişir (panel/istek.md).
// Dosya bu haliyle dururken ana sayfada bölüm görünmez.
bulgu(async () => {
  const kopruler = await yukle("kopruler");
  const yss = kopruler[4];
  const haftaIci = yss.hiz[0];
  const cumartesi = yss.hiz[1];
  const pazar = yss.hiz[2];

  const enYavasSaat = haftaIci.indexOf(Math.min(...haftaIci));
  const enHizliSaat = haftaIci.indexOf(Math.max(...haftaIci));
  const enYavasHiz = Math.round(haftaIci[enYavasSaat]);
  const enHizliHiz = Math.round(haftaIci[enHizliSaat]);
  const pazarEnYavas = Math.round(pazar[enYavasSaat]);

  return {
    baslik: "Yavuz Sultan Selim Köprüsü en yavaş gece",
    metin: [
      `${yss.ad} üzerinde olağan bir hafta içi gününde trafik en yavaş ${saatte(enYavasSaat)} akıyor ve ortalama hız ${enYavasHiz} km/sa seviyesine iniyor. Sabah ${saatte(enHizliSaat)} ise ortalama hız ${enHizliHiz} km/sa düzeyine çıkıyor.`,
      `Cumartesi ve pazar günleri de en yavaş saat değişmiyor; pazar günü ${saatte(enYavasSaat)} ortalama hız ${pazarEnYavas} km/sa ölçülüyor. Bu durum gece saatlerinde ağır vasıta ve transit yük taşımacılığı geçişlerinin yoğunlaşmasından kaynaklanıyor olabilir.`,
    ],
    cizgi: {
      etiketler: SAATLER.map(saat),
      birim: "km/sa",
      enAz: 60,
      seriler: [
        { ad: "Hafta içi", veri: haftaIci, renk: RENK.karayolu },
        { ad: "Cumartesi", veri: cumartesi, renk: RENK.rayli },
        { ad: "Pazar", veri: pazar, renk: RENK.gri },
      ],
    },
    not: "2024 yılı köprü hız ölçümleri.",
  };
});
