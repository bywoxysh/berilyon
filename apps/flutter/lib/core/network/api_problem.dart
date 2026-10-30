import '../session/session_store.dart';

class ApiProblem implements Exception {
  const ApiProblem(this.status, this.code, {this.requestId});
  final int status;
  final String code;
  final String? requestId;
  @override
  String toString() => 'ApiProblem($status, $code)';
}

String readableProblem(Object error) {
  if (error is SessionStoreFailure) {
    return 'Güvenli oturum deposuna erişilemiyor. Sistem anahtarlığını açıp yeniden dene.';
  }
  if (error is ApiProblem) {
    return switch (error.code) {
      'invalid_credentials' => 'Kullanıcı adı veya parola yanlış.',
      'origin_rejected' =>
        'Önizleme adresi sunucuyla uyuşmuyor. IDE’de yönlendirdiğin portun adresinden yeniden aç.',
      'authentication_required' => 'Oturumun sona erdi. Yeniden giriş yap.',
      'user_tag_taken' => 'Bu arkadaş etiketi kullanılıyor.',
      'rate_limited' => 'Çok sık işlem yaptın. Biraz bekleyip yeniden dene.',
      'conversation_unavailable' => 'Bu sohbete erişilemiyor.',
      'call_ended' => 'Görüşme sona ermiş.',
      'file_too_large' => 'Dosya en fazla 10 MB olabilir.',
      'empty_file' => 'Boş bir dosya gönderilemez.',
      'profile_image_too_large' => 'Profil fotoğrafı en fazla 1 MB olabilir.',
      'invalid_profile_image' =>
        'Geçerli bir görsel seç (en fazla 4096 × 4096).',
      'invite_unavailable' => 'Davet kodu geçersiz veya süresi dolmuş.',
      'group_full' => 'Bu grup dolu.',
      'timeout' => 'Bağlantı yanıt vermedi. Yeniden deneyebilirsin.',
      _ => 'İşlem tamamlanamadı. Bağlantını kontrol edip yeniden dene.',
    };
  }
  return 'İşlem tamamlanamadı. Yeniden deneyebilirsin.';
}
