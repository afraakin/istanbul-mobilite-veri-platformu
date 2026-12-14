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
SELECT b.kopru, b.tarih, b.saat, b.ort_arac,
       g.ort_arac AS gecen_hafta,
       round(b.ort_arac - g.ort_arac, 1) AS fark
FROM lake.gold.kopru_saatlik b
JOIN lake.gold.kopru_saatlik g
  ON b.kopru = g.kopru
 AND b.saat = g.saat
 AND g.tarih = date_sub(b.tarih, 7);

-- Adım 2. Bakım ekibinin sorusu: gece 03.00'te trafiği haftadan haftaya en çok oynayan köprü
-- Her köprü için saat 3 satırlarında fark'ın mutlak değerinin ortalaması (abs), büyükten küçüğe.
SELECT kopru, round(avg(abs(fark)), 1) AS ort_oynama
FROM lake.gold.kopru_haftalik
WHERE saat = 3
GROUP BY kopru
ORDER BY ort_oynama DESC;

-- Performans notu. Her sorunun altındaki Cevap satırını doldurun; satırlar -- ile başlar.
-- 1. Spark Adım 1'deki join için hangi stratejiyi seçti? Planın hangi satırında gördünüz, neden bu stratejiyi seçti?
-- Cevap: Spark BroadcastHashJoin seçti. EXPLAIN planında "BroadcastHashJoin ... Inner, BuildRight" satırında gördüm.
-- Sağdaki g okuması BroadcastExchange ile tüm işçilere yayınlandı.
-- Çünkü lake.gold.kopru_saatlik tablosu .files sorgusuna göre 1 dosya ve yaklaşık 206,7 KB. Yayın eşiğinin (varsayılan 10 MB) çok altında.
-- Küçük tabloyu yaymak, iki tabloyu sıralayıp karıştırmaktan (SortMergeJoin) ucuz.
-- 2. lake.gold.kopru_haftalik kaç dosyadan oluşuyor? Bu tabloya partition ekler miydiniz? Neden?
-- Cevap: Tablo 1 dosyadan oluşuyor. Ortalama dosya boyutu 260,8 KB.
-- Partition eklemezdim. Tablo 37.226 satır ve tek küçük dosyada zaten rahat okunuyor.
-- Partition aynı veriyi çok sayıda daha küçük dosyaya böler. Okuma ve dosya yönetimi yükü artar, kazanç olmaz.
-- Bu, Uygulama 4'te gördüğümüz küçük dosya sorunuyla aynı mantık.
-- 3. Adım 2'nin sonucuna göre bakım ekibi geçen haftanın gece trafiğine hangi köprüde en az güvenebilir?
-- Cevap: Yavuz Sultan Selim Köprüsü. Saat 03.00'te haftadan haftaya ortalama oynama 13,1 araç.
-- Diğerlerinin hepsinden yüksek: Haliç 7,2, 15 Temmuz Şehitler 6,0, Fatih Sultan Mehmet 5,5, Galata 4,5.