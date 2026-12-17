# Veri Takip (iOS Wi-Fi & Veri Kullanım Uygulaması)

iPhone üzerinde **Wi-Fi odaklı** (ve yardımcı Hücresel destekli) günlük/aylık veri tüketimini, anlık bağlantı hızını, geçmiş analizlerini ve kota hedeflerini takip etmek için tasarlanmış sade, hızlı ve reklamsız yerel **SwiftUI (iOS 17+)** uygulaması.

---

## ✨ Özellikler

- **Özet Ekranı:**
  - Wi-Fi ana odakta, Hücresel yardımcı kart düzeni
  - Gerçek zamanlı bağlantı hızı (`KB/s` – `MB/s`) ve aktif ağ durumu (`Wi-Fi`, `Hücresel`, `Çevrimdışı`)
  - **İndirme (`↓`)** ve **Yükleme (`↑`)** veri ayrımı
  - Aylık (aktif dönem) kullanım özeti ve kota doluluk çubukları
- **Analiz & Geçmiş Ekranı:**
  - **Son 7 Gün** ve **Son 30 Gün** etkileşimli Swift Charts grafikleri (parmağınızla güne dokunarak detay görme)
  - Günlük ortalama tüketim, en yoğun gün ve **ay sonu tüketim tahmini**
  - Wi-Fi İndirme / Yükleme oran çubuğu ve günlük kayıt dökümü
- **Kota & Ayarlar Ekranı:**
  - İsteğe bağlı **Aylık / Günlük Wi-Fi** ve **Aylık Hücresel** kota hedefleri + erken uyarı bildirimleri (`%75`, `%80`, `%90` ve `%100`)
  - Özel fatura / takip dönem başlangıç günü seçimi (`Ayın 1'i – 28'i`)
  - **Sistem (Otomatik Açık/Koyu)**, **Açık**, **Koyu** ve **Saf Siyah (OLED)** tema seçenekleri
  - Dönem ortası kurulumlar için başlangıç verisi kalibrasyonu ve **CSV dışa aktarma**
  - `kern.boottime` destekli yeniden başlatma (reboot) ve 4 GB sayaç taşma koruması
- **Ana Ekran & Kilit Ekranı Widget'ı:**
  - Küçük, Orta (7 günlük mini grafikli) ve Kilit Ekranı Widget desteği

---

## 🚀 GitHub Üzerinde `.ipa` Paketleme (Mac Gerektirmez)

Bu repoda [`.github/workflows/build-ipa.yml`](.github/workflows/build-ipa.yml) otomasyonu hazırdır:

1. Kodlar GitHub reponuza yüklendiği anda (`main` dalına push edildiğinde) GitHub'ın **macOS** sunucusu otomatik olarak çalışır (~1–2 dakika sürer).
2. Derleme tamamlandığında GitHub reponuzun sağ tarafındaki **Releases** bölümünden (veya **Actions** sekmesindeki `VeriTakip-iOS-IPA` çıktısından) hazır `.ipa` dosyasını indirebilirsiniz:
   - **`VeriTakip.ipa` *(Önerilen)*:** Ana uygulama + Ana Ekran Widget'ı dahil tam sürüm.
   - **`VeriTakip-Lite.ipa`:** Ücretsiz Apple ID'nin haftalık App ID kotası dolarsa tek hak kullanan Widget'sız yedek sürüm.

---

## 📲 Windows Bilgisayardan iPhone'a Ücretsiz Kurulum (Sideloadly)

Mac bilgisayar veya ücretli geliştirici hesabı olmadan Windows üzerinden kurmak için en pratik yöntem **Sideloadly**'dir:

1. Bilgisayarınızda **iTunes** ve **iCloud**'un (Microsoft Store sürümü değil, Apple'ın kendi web sitesindeki Windows kurulum sürümleri) kurulu olduğundan emin olun.
2. Resmi sitesinden (`sideloadly.io`) **Sideloadly** aracını indirip açın.
3. iPhone'unuzu kablo ile bilgisayara bağlayın ve telefonda çıkan **"Bu Bilgisayara Güven"** uyarısını onaylayın.
4. GitHub'dan indirdiğiniz **`VeriTakip.ipa`** dosyasını Sideloadly penceresine sürükleyin, **Apple ID** e-posta adresinizi yazıp **Start** butonuna basın.
5. Kurulum bittiğinde iPhone'unuzda bir defaya mahsus şu izinleri açın:
   - **Ayarlar → Genel → VPN ve Aygıt Yönetimi** → Kendi Apple ID'nize dokunup **"Güven"** deyin.
   - **Ayarlar → Gizlilik ve Güvenlik → Geliştirici Modu** *(en altta)* → Açık konuma getirip telefonu yeniden başlatın.
6. Ana ekranda **Veri Takip** uygulamasını açabilir, dilerseniz ana ekrana basılı tutup `+` menüsünden **Veri Takip Widget**'ını ekleyebilirsiniz! *(Not: Sideloadly'de Wi-Fi üzerinden otomatik yenileme açıksa 7 günlük ücretsiz imza bilgisayar aynı ağdayken otomatik yenilenir.)*
