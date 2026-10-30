# qubecord

QC gizli ilimler dosyası

## Ortak arayüz

Web ve Windows arayüzü `apps/flutter` altında Flutter/Dart ile geliştirilir. Önce `AGENTS.md` dosyasını okuyun. Değişiklikleri ayrı dalda yapıp Pull Request açın.

`Windows EXE` ve `Flutter Web` workflow’ları test paketleri üretir. İki platformu aynı commit’ten yayınlamak için `Publish Flutter Web and Windows` workflow’unu main dalında çalıştırın. Sunucu bağlantısı için `QUBECORD_DEPLOY_CONFIG` repository secret kurulmalıdır; ayrıntı `docs/FLUTTER-YAYIN-KURULUMU.md` dosyasında.

Backend ve veritabanı bu frontend deposuna dahil değildir. API sözleşmesini değiştiren işler sunucu tarafıyla koordine edilir. Parola, .env, imza veya SSH özel anahtarlarını commit etmeyin.
