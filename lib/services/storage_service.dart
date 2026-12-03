import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';

class StorageService {
  static Future<String> uploadInstallationPhoto(
    XFile photo,
    String customerId,
  ) async {
    final bytes = await photo.readAsBytes();

    final ref = FirebaseStorage.instance
        .ref()
        .child('installation_reports')
        .child(customerId)
        .child('${DateTime.now().millisecondsSinceEpoch}_${photo.name}');

    await ref.putData(
      bytes,
      SettableMetadata(
        contentType: 'image/jpeg',
      ),
    );

    final downloadUrl = await ref.getDownloadURL();

    return downloadUrl;
  }
}
