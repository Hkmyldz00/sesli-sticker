# Sesli Sticker Studio

Android için Flutter uygulaması. Videodan 1–10 saniyelik bölüm seçer; orijinal sesi koruyabilir, mikrofon kaydı veya cihazdan seçilen ses dosyasını videoya ekleyebilir. Sonucu MP4 olarak önizleyip paylaşır.

## APK üretimi

Bu arşiv kaynak projedir; derlenmiş APK değildir. APK üretmek için GitHub'a yükleyip **Actions → APK Olustur → Run workflow** adımlarını izleyin. İş akışı tamamlanınca `sesli-sticker-apk` Artifact'inden `app-release.apk` dosyasını indirin.

Alternatif olarak Flutter 3.x ve Android SDK kurulu bilgisayarda:

```bash
flutter create --platforms=android --org com.sesli.sticker --project-name sesli_app app
cp pubspec.yaml app/pubspec.yaml
rm -rf app/lib && cp -r lib app/lib
cd app
flutter pub get
flutter build apk --release
```

Çıktı: `app/build/app/outputs/flutter-apk/app-release.apk`

## Gerekli Android ayarları

- `minSdk` en az 24 olmalı.
- `android/app/src/main/AndroidManifest.xml` içine `<uses-permission android:name="android.permission.RECORD_AUDIO"/>` eklenmeli.

Not: FFmpeg bağımlılığının Android mimarisi ve lisans/codec kapsamı, kullandığınız paket sürümüne göre değişebilir. Dağıtımdan önce gerçek cihazda test edin.
