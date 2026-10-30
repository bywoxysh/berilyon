import 'update_service.dart';

UpdateService createUpdateService() => UnavailableUpdateService(
  'Web sürümü yayınlandığında tarayıcıdan alınır. Açık görüşme otomatik yenilenmez.',
);
