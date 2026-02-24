import 'dart:io';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:photo_view/photo_view.dart';
import 'package:saver_gallery/saver_gallery.dart';

import '../interfaces/database_interface.dart';
import '../l10n/app_localizations.dart';
import '../models/attachment_data.dart';
class AttachmentService
{
  final _imagePicker = ImagePicker();
  final String parentType;
  final String parentId;

  AttachmentService({required this.parentType, required this.parentId});

  Future<List<AttachmentData>> showAttachmentOptions(BuildContext context) async {
    FocusScope.of(context).unfocus();
    final result = await showModalBottomSheet(
      context: context,
      builder: (context) {
        return SafeArea(
          child: Wrap(
            children: [
              ListTile(
                leading: const Icon(Icons.camera_alt),
                title: Text(AppLocalizations.of(context)!.attachment_service_camera),
                onTap: () async {
                  final List<AttachmentData> attachments = await _openCamera();
                  if(context.mounted) Navigator.pop(context, attachments);
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_library),
                title: Text(AppLocalizations.of(context)!.attachment_service_gallery),
                onTap: () async {
                  final List<AttachmentData> attachments = await _openGallery();
                  if(context.mounted) Navigator.pop(context, attachments);
                },
              ),
              ListTile(
                leading: const Icon(Icons.attach_file),
                title: Text(AppLocalizations.of(context)!.attachment_service_files),
                onTap: () async {
                  final List<AttachmentData> attachments = await _pickFile();
                  if(context.mounted) Navigator.pop(context, attachments);
                },
              ),
            ],
          ),
        );
      },
    );
    return result ?? [];
  }

  Future<List<AttachmentData>> _pickFile() async
  {
    final results = await FilePicker.platform.pickFiles(
      type: FileType.any, // FileType.image, FileType.custom (pdf), etc.
      allowMultiple: true,
    );

    if (results != null) {
      List<AttachmentData> attachments = [];

      for (var result in results.files)
      {
        if (result.path != null)
        {
          String md5hash = await AttachmentData.calculateHash(result.path ?? "");
          attachments.add(AttachmentData.createNew(filename: result.name, path: result.path ?? "", md5hash: md5hash, parentType: parentType, parentId: parentId, isDeleted: 0));
        }
      }
      return attachments;
    }
    else
    {
      return [];
    }
  }

  Future<List<AttachmentData>> _openCamera() async {
    final pickedImage = await _imagePicker.pickImage(source: ImageSource.camera);
    if (pickedImage != null) {
      String md5hash = await AttachmentData.calculateHash(pickedImage.path);
      List<AttachmentData> attachments = [AttachmentData.createNew(filename: p.basename(pickedImage.path), path: pickedImage.path, md5hash: md5hash, parentType: parentType, parentId: parentId, isDeleted: 0)];

      return attachments;
    }
    else
    {
      return [];
    }
  }

  Future<List<AttachmentData>> _openGallery() async {
    final pickedImages = await _imagePicker.pickMultiImage();
    if (pickedImages.isNotEmpty)
    {
      List<AttachmentData> attachments = [];
      for (final pickedImage in pickedImages)
      {
        String md5hash = await AttachmentData.calculateHash(pickedImage.path);
        attachments.add(AttachmentData.createNew(filename: p.basename(pickedImage.path), path: pickedImage.path, md5hash: md5hash, parentType: parentType, parentId: parentId, isDeleted: 0));
      }

      return attachments;
    }
    else
    {
      return [];
    }
  }

  bool isImageFile(String path) {
    final ext = p.extension(path).toLowerCase();
    return [".png", ".jpg", ".jpeg", ".gif", ".bmp", ".webp"].contains(ext);
  }

  Future<void> saveAttachmentsToDatabase(BuildContext context, List<AttachmentData> attachments, String parentType, String parentId) async
  {
    final appDir = await _createAppFilesDir(parentType, parentId);
    for (AttachmentData attachment in attachments)
    {
      try
      {
        final String fileName = p.basename(attachment.path);
        if (attachment.path != p.join(appDir, fileName))
        {
          final File savedFile = await File(attachment.path).copy(p.join(appDir, fileName));

          if (await savedFile.exists())
          {
            String md5hash = await AttachmentData.calculateHash(savedFile.path);
            await DatabaseInterface.instance.insertAttachment(AttachmentData(id: attachment.id, filename: attachment.filename, path: savedFile.path, md5hash: md5hash, parentType: parentType, parentId: parentId, isDeleted: 0, lastModified: attachment.lastModified));
          }
          else
          {
            print(AppLocalizations.of(context)!.attachment_service_failed_to_copy_file(savedFile.path));
          }
        }
        else
        {
          await DatabaseInterface.instance.insertAttachment(AttachmentData(id: attachment.id, filename: attachment.filename, path: attachment.path, md5hash: attachment.md5hash, parentType: parentType, parentId: parentId, isDeleted: attachment.isDeleted, lastModified: attachment.lastModified));
        }
      }
      catch (e)
      {
        print(AppLocalizations.of(context)!.attachment_service_db_failed_to_process_attachment(attachment.path, e.toString()));
        continue;
      }
    }
  }

  Future<String> _createAppFilesDir(String parentType, String parentId) async {
    final dir = await getApplicationDocumentsDirectory();
    final filesDir = Directory(p.join(dir.path, "${parentType}_attachments", parentId));
    if (!await filesDir.exists()) {
      await filesDir.create(recursive: true);
    }
    return filesDir.path;
  }
}

class ImageViewer{
  static void show(BuildContext context, String imagePath) {
    showDialog(
      context: context,
      builder: (context) {
        return FullScreenImage(imagePath: imagePath);
      },
    );
  }
}
class FullScreenImage extends StatelessWidget
{
  final String imagePath;

  const FullScreenImage({super.key, required this.imagePath});

  @override
  Widget build(BuildContext context)
  {
    return SizedBox(
      height: MediaQuery.of(context).size.height,
      child: Stack(
        children: [
          PhotoView(
            imageProvider: FileImage(File(imagePath)),
            minScale: PhotoViewComputedScale.contained,
            maxScale: PhotoViewComputedScale.covered * 3,
          ),
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(onPressed: () async {
                    print("Saving image to gallery: $imagePath");
                    await saveImageToGallery(context, imagePath).then(
                      (bool? success) {
                        if(context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(success == true ? AppLocalizations.of(context)!.attachment_service_image_saved_to_gallery : AppLocalizations.of(context)!.attachment_service_failed_to_save_image)),
                        );
                        }
                      }
                    );
                  }, icon: Icon(Icons.save_alt), color: Colors.white,),
                IconButton(onPressed: () {Navigator.of(context).pop();}, icon: Icon(Icons.close), color: Colors.white),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<bool> saveImageToGallery(BuildContext context, String imagePath) async {
    if(!await checkAndRequestPermissions(skipIfExists: false)) return false;
    final PackageInfo packageInfo = await PackageInfo.fromPlatform();
    final String appName = packageInfo.appName;
    final SaveResult result = await SaverGallery.saveImage(
        File(imagePath).readAsBytesSync(),
        androidRelativePath: "Pictures/$appName/",
        fileName: p.basename(imagePath),
        skipIfExists: false);
    return result.isSuccess;
  }

  Future<bool> checkAndRequestPermissions({required bool skipIfExists}) async {
    if (!Platform.isAndroid && !Platform.isIOS) {
      return false; // Only Android and iOS platforms are supported
    }

    if (Platform.isAndroid) {
      final deviceInfo = await DeviceInfoPlugin().androidInfo;
      final sdkInt = deviceInfo.version.sdkInt;

      if (skipIfExists) {
        // Read permission is required to check if the file already exists
        return sdkInt >= 33
            ? await Permission.photos.request().isGranted
            : await Permission.storage.request().isGranted;
      } else {
        // No read permission required for Android SDK 29 and above
        return sdkInt >= 29 ? true : await Permission.storage.request().isGranted;
      }
    } else if (Platform.isIOS) {
      // iOS permission for saving images to the gallery
      return skipIfExists
          ? await Permission.photos.request().isGranted
          : await Permission.photosAddOnly.request().isGranted;
    }

    return false; // Unsupported platforms
  }
}