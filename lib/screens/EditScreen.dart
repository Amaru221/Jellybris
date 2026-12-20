// the purpose of this file is to allow you to edit a entry in your library

import 'dart:convert';

import 'package:auto_size_text/auto_size_text.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_star/flutter_star.dart';
import 'package:intl/intl.dart';
import 'package:jellybris/providers/fixRichText.dart';
import 'package:jellybris/widgets/ToggleEditPreviewButton.dart';
import 'package:jellybris/widgets/roundedImageWithShadow.dart';
import 'package:jellybris/services/achievement_service.dart';
import 'package:jellybris/services/image_picker_service.dart';
import 'package:isar/isar.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/l10n/app_localizations.dart';
import 'package:jellybris/variables.dart';
import 'package:package_info_plus/package_info_plus.dart' as p_info;
import 'package:tentacle/tentacle.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:built_collection/built_collection.dart';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:sentry_flutter/sentry_flutter.dart';

class EditScreen extends StatefulWidget {
  bool offline;
  Entry entry;

  EditScreen({
    super.key,
    required this.entry,
    this.offline = false,
  });

  @override
  _EditScreenState createState() => _EditScreenState(
        entry: entry,
        offline: offline,
      );
}

class _EditScreenState extends State<EditScreen> {
  bool editMode = true;
  bool offline;
  bool changed = false;
  bool _ratingTouched = false;
  Entry entry;
  _EditScreenState({
    required this.entry,
    this.offline = false,
  });
  double imageWidth = 0;
  bool updatedImageWidth = false;
  bool isEditingDescription = false;
  TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _tagController = TextEditingController();
  List<String> tags = [];
  TextEditingController _titleController = TextEditingController();
  final FocusNode _titleFocusNode = FocusNode();
  TextEditingController _releaseDateController = TextEditingController();
  late String _tempImagePath;

// check if it is liked or not by checking the database
  Future<bool> checkLiked(String id) async {
    final isar = Isar.getInstance();
    final entries = await isar?.entrys.where().idEqualTo(id).findFirst();

    return entries?.isFavorited ?? false;
  }

  @override
  void initState() {
    super.initState();
    checkLiked(entry.id).then((value) {
      entry.isFavorited = value;
    });
    _tempImagePath = entry.imagePath;
    tags = List<String>.from(entry.tags);
    _titleController = TextEditingController(text: entry.title);
    _releaseDateController = TextEditingController(text: entry.releaseDate);
    _descriptionController = TextEditingController(text: entry.description);
    logger.i("isarId: ${entry.isarId}");
    logger.i("rating: ${entry.rating}");
    if (entry.rating < 0) {
      entry.rating = 0;
    }
  }

  @override
  void dispose() {
    super.dispose();
  }

  void handleImageSize(Size imageSize) {
    // Do something with the image size obtained from the callback
    logger.f('Image size: ${imageSize.width} x ${imageSize.height}');
    // wait until build is done then set state but do it only once
    if (!updatedImageWidth) {
      setState(() {
        imageWidth = imageSize.width;
        updatedImageWidth = true;
      });
    }
  }

  // pick an image from the gallery
  Future<void> _pickImage() async {
    final File? image = await ImagePickerService.pickImage();
    if (image != null) {
      await saveImageToDocumentsDirectory(image);
    }
  }

  Future<void> saveImageToDocumentsDirectory(File image) async {
    final documentsDir = await getApplicationDocumentsDirectory();
    final fileName = p.basename(image.path);
    final savedImage = await image.copy('${documentsDir.path}/$fileName');

    // Store the image path temporarily instead of directly assigning it to entry
    setState(() {
      _tempImagePath = savedImage.path;
    });
  }

  bool isTablet(BuildContext context) {
    final shortestSide = MediaQuery.of(context).size.shortestSide;

    return shortestSide > 600;
  }

  Future<void> saveToDevice() async {
    final isar = Isar.getInstance();
    entry.tags = tags;
    entry.description = _descriptionController.text;
    if (_tempImagePath != null) {
      entry.imagePath = _tempImagePath!;
    }

    await isar?.writeTxn(() async {
      await isar.entrys.put(entry);
    });
    if (_ratingTouched && entry.rating >= 0) {
      _ratingTouched = false;
      try {
        await AchievementService.instance.onRatingChanged(
          itemId: entry.id,
          rating: entry.rating,
        );
      } catch (e) {
        logger.w('Could not record user rating achievement: $e');
      }
    }
  }

  Future<void> saveToServer() async {
    final isar = Isar.getInstance();
    bool imageChanged = false;
    final entry2 =
        await isar!.entrys.where().idEqualTo(this.entry.id).findFirst();
    if (_tempImagePath != null) {
      entry.imagePath = _tempImagePath!;
    }
    if (entry2!.imagePath != entry.imagePath) {
      imageChanged = true;
    }
    entry.tags = tags;
    entry.description = _descriptionController.text;

    await saveToDevice();

    final prefs = await SharedPreferences.getInstance();
    p_info.PackageInfo packageInfo = await p_info.PackageInfo.fromPlatform();
    final server = prefs.getString('server')!;
    final token = prefs.getString('accessToken')!;
    final version = packageInfo.version;
    const _client = "Jellybris";
    const _device = "Unknown Device";
    const _deviceId = "Unknown Device id";

    final url = server + '/Items/' + entry.id;
    var headers = {
      'Accept': 'application/json',
      'Accept-Language': 'en-US,en;q=0.5',
      'Accept-Encoding': 'gzip, deflate',
      'Content-Type': 'application/json',
      "Authorization":
          "MediaBrowser Client=\"$_client\", Device=\"$_device\", DeviceId=\"$_deviceId\", Version=\"$version\", Token=\"$token\"",
      'Connection': 'keep-alive',
      'Origin': server,
      'Host': server.substring(server.indexOf("//") + 2, server.length),
    };
    final api = Tentacle(basePathOverride: server).getItemUpdateApi();
    DateTime? dateTime;
    bool useSentry = prefs.getBool('useSentry') ?? false;
    try {
      dateTime = DateTime.parse(entry.releaseDate);
    } catch (e, s) {
      if (useSentry) await Sentry.captureException(e, stackTrace: s);
      try {
        dateTime = DateTime.parse(
          entry.releaseDate.replaceAll(' ', '-'),
        );
      } catch (e, s) {
        if (useSentry) await Sentry.captureException(e, stackTrace: s);
        logger.e(e.toString());
      }
    }
    // body of the request
    try {
      BaseItemDtoBuilder builder = BaseItemDtoBuilder();
      builder.name = entry.title;
      builder.overview = entry.description;
      if (dateTime != null) builder.premiereDate = dateTime;
      builder.tags = ListBuilder<String>(tags);
      BaseItemDto baseItemDto = builder.build();
      //(b) => {
      //  b.name = entry.title,
      //  b.overview = entry.description,
      //  if (dateTime != null) b.premiereDate = dateTime,
      //  b.tags = ListBuilder<String>(tags),
      //},
      final response = await api.updateItem(
        itemId: entry.id,
        baseItemDto: baseItemDto,
        headers: headers,
      );
      logger.d(response.toString());
    } catch (e, s) {
      if (useSentry) await Sentry.captureException(e, stackTrace: s);
      logger.e(e.toString());
      // display error message
      await showDialog(
        context: context,
        builder: (BuildContext context) {
          return AlertDialog(
            title: Text(
              AppLocalizations.of(context)?.error ?? "Error",
            ),
            content: Text(
              e.toString(),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                },
                child: Text(
                  AppLocalizations.of(context)?.ok ?? "Ok",
                ),
              ),
            ],
          );
        },
      );
    }
    if (imageChanged) {
      final api2 = Tentacle(basePathOverride: server).getImageApi();
      // get the image encoded in base64
      File imagefile = File(entry.imagePath);
      MultipartFile file = await MultipartFile.fromFile(
        entry.imagePath,
        filename: entry.imagePath,
      );
      // get length of file
      headers = {
        'Accept': 'application/json',
        'Accept-Language': 'en-US,en;q=0.5',
        'Accept-Encoding': 'gzip, deflate',
        'Content-Type': 'multipart/form-data',
        "Authorization":
            "MediaBrowser Client=\"$_client\", Device=\"$_device\", DeviceId=\"$_deviceId\", Version=\"$version\", Token=\"$token\"",
        'Connection': 'keep-alive',
        'Origin': server,
        'Host': server.substring(server.indexOf("//") + 2, server.length),
        'Content-Length': '${file.length}',
      };
      try {
        final response = await api2.setItemImage(
          itemId: entry.id,
          imageType: ImageType.primary,
          headers: headers,
        );
        // tell if the image was uploaded or not
      } catch (e, s) {
        if (useSentry) await Sentry.captureException(e, stackTrace: s);
        logger.e(e.toString());
      }
    }
    logger.d(url);
    // if (entries?.isFavorited == false) {
    //   try {
    //     final response = await api.unmarkFavoriteItem(
    //         userId: userId, itemId: id, headers: headers, url: server);
    //     logger.d(response.data.toString());
    //   } catch (e) {
    //     logger.e(e.toString());
    //   }
    // } else {
    //   try {
    //     final response = await api.markFavoriteItem(
    //         userId: userId, itemId: id, headers: headers, url: server);
    //     logger.d(response.data.toString());
    //   } catch (e) {
    //     logger.e(e.toString());
    //   }
    // }
  }

  void toggleEditDescription() {
    setState(() {
      isEditingDescription = !isEditingDescription;
    });
  }

  void _insertText(String textToInsertFront, String textToInsertBack) {
    final text = _descriptionController.text;
    final textSelection = _descriptionController.selection;
    // if highlighting text, then wrap the text in the markdown
    // if not, then just insert the markdown
    if (textSelection.start != textSelection.end) {
      final textBefore = text.substring(0, textSelection.start);
      final textAfter = text.substring(textSelection.end, text.length);
      final newText = '$textBefore$textToInsertFront'
          '${text.substring(textSelection.start, textSelection.end)}'
          '$textToInsertBack$textAfter';
      _descriptionController.value = TextEditingValue(
        text: newText,
        selection: TextSelection.collapsed(
          offset: textBefore.length +
              textToInsertFront.length +
              textSelection.end -
              textSelection.start,
        ),
      );
    } else {
      final newText = '$text$textToInsertFront$textToInsertBack';
      _descriptionController.value = TextEditingValue(
        text: newText,
        selection: TextSelection.collapsed(
          offset: text.length + textToInsertFront.length,
        ),
      );
    }
  }

  ButtonStyle _buttonStyle(bool isSelected) {
    return TextButton.styleFrom(
      foregroundColor: isSelected
          ? Theme.of(context).primaryTextTheme.labelLarge!.color
          : Colors.grey,
      // set the background color to a non-transparent color if selected and a different non-transparent color if not selected
      backgroundColor: isSelected
          ? Theme.of(context).primaryTextTheme.labelLarge?.background?.color ??
              Colors.purple.withOpacity(0.2)
          : Colors.grey.withOpacity(0.2),
    );
  }

  Widget _buildMarkdownToolbar(BuildContext context) {
    final loc = AppLocalizations.of(context);
    Widget tool(IconData icon, String tooltip, VoidCallback onPressed) {
      return IconButton(
        icon: Icon(icon),
        tooltip: tooltip,
        onPressed: onPressed,
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        color: Colors.purple.withOpacity(0.2),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceEvenly,
        children: <Widget>[
          tool(Icons.format_bold, loc?.bold ?? 'Bold',
              () => _insertText('**', '**')),
          tool(Icons.format_italic, loc?.italic ?? 'Italic',
              () => _insertText('_', '_')),
          tool(Icons.link, loc?.link ?? 'Link',
              () => _insertText('[', '](url)')),
          tool(Icons.looks_one, loc?.heading ?? 'Heading',
              () => _insertText('# ', '')),
          tool(Icons.list, loc?.list ?? 'List',
              () => _insertText('\n- ', '')),
          tool(Icons.code, loc?.code ?? 'Code', () => _insertText('`', '`')),
        ],
      ),
    );
  }

  DateTime _initialReleaseDate() {
    try {
      return DateTime.parse(entry.releaseDate);
    } catch (e, s) {
      Sentry.captureException(e, stackTrace: s);
      try {
        return DateTime.parse(entry.releaseDate.replaceAll(' ', '-'));
      } catch (e, s) {
        Sentry.captureException(e, stackTrace: s);
        return DateTime.now();
      }
    }
  }

  Future<void> _showDatePicker(BuildContext context) async {
    final initial = _initialReleaseDate();
    final now = DateTime.now();
    final firstDate = DateTime(1800);
    final lastDate = DateTime(now.year + 50, 12, 31);
    final safeInitial = initial.isBefore(firstDate)
        ? firstDate
        : (initial.isAfter(lastDate) ? lastDate : initial);
    final result = await showDatePicker(
      context: context,
      initialDate: safeInitial,
      firstDate: firstDate,
      lastDate: lastDate,
      helpText: AppLocalizations.of(context)?.releaseDateTitle ??
          'Release Date',
      builder: (context, child) => KeyedSubtree(
        key: const Key('editReleaseDateDialog'),
        child: child ?? const SizedBox.shrink(),
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      entry.releaseDate = DateFormat('dd MM yyyy').format(result);
      changed = true;
    });
  }

  Widget _buildCover(double width, {required bool editable}) {
    final cover = RoundedImageWithShadow(
      imageUrl: _tempImagePath,
      radius: 15,
      ratio: 0.75,
      size: Size(width, width * 1.5),
    );
    if (!editable) return cover;
    return Stack(
      children: [
        cover,
        Positioned.fill(
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(15),
              onTap: () {
                changed = true;
                _pickImage();
              },
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.grey.withOpacity(0.5),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: const Center(
                  child: Icon(
                    Icons.camera_alt,
                    color: Colors.white,
                    size: 42,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRatingRow(BuildContext context, {required bool interactive}) {
    final loc = AppLocalizations.of(context);
    final rating = CustomRating(
      max: 5,
      score: entry.rating / 2,
      star: Star(
        fillColor: Color.lerp(
          Colors.red,
          Colors.yellow,
          (entry.rating / 10).clamp(0.0, 1.0),
        )!,
        emptyColor: Colors.grey.withOpacity(0.5),
      ),
      onRating: (double score) {
        entry.rating = score * 2;
        if (interactive) {
          changed = true;
          _ratingTouched = true;
        }
        setState(() {});
      },
    );
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 4,
      children: [
        Text(loc?.rating ?? 'Rating: ', style: const TextStyle(fontSize: 18)),
        if (interactive) rating else IgnorePointer(child: rating),
      ],
    );
  }

  Widget _buildFields(
    BuildContext context, {
    required bool wide,
    required bool compact,
  }) {
    final loc = AppLocalizations.of(context);
    final titleStyle = TextStyle(fontSize: compact ? 18 : 20);
    final dateButton = TextButton(
      key: const Key('editReleaseDateButton'),
      onPressed: editMode ? () => _showDatePicker(context) : null,
      child: Text(entry.releaseDate),
    );
    final dateRow = Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 4,
      children: [
        Text(loc?.releaseDate ?? 'Release Date: ',
            style: TextStyle(fontSize: compact ? 18 : 20)),
        if (editMode) dateButton else Text(entry.releaseDate),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (editMode)
          TextField(
            key: const Key('editTitleField'),
            style: titleStyle,
            controller: _titleController,
            focusNode: _titleFocusNode,
            decoration: InputDecoration(
              labelText: loc?.title ?? 'Title',
              border: const OutlineInputBorder(),
            ),
            onChanged: (value) {
              entry.title = value;
              changed = true;
            },
          )
        else
          AutoSizeText(
            entry.title,
            maxLines: 3,
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: compact ? 24 : 30),
          ),
        const SizedBox(height: 12),
        dateRow,
        const SizedBox(height: 8),
        _buildRatingRow(context, interactive: editMode),
      ],
    );
  }

  Widget _buildTagsPreview() {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final tag in tags) Chip(label: Text(tag)),
      ],
    );
  }

  Widget _buildDescriptionPreview() {
    return MarkdownBody(
      data: fixRichText(_descriptionController.text),
      extensionSet: md.ExtensionSet(
        md.ExtensionSet.gitHubFlavored.blockSyntaxes,
        <md.InlineSyntax>[
          md.EmojiSyntax(),
          ...md.ExtensionSet.gitHubFlavored.inlineSyntaxes
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () async {
            // update the page so that the liked comics are at the top
            Navigator.pop(context, entry);
          },
        ),
        title: Text(editMode
            ? (loc?.edit ?? 'Edit')
            : (loc?.preview ?? 'Preview')),
        actions: [
          IconButton(
            tooltip: editMode
                ? (loc?.preview ?? 'Preview')
                : (loc?.edit ?? 'Edit'),
            icon: Icon(editMode ? Icons.visibility : Icons.edit),
            onPressed: () {
              setState(() {
                editMode = !editMode;
              });
            },
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final wide = width >= 720;
          final horizontalPadding = width < 480 ? 12.0 : 20.0;
          final coverWidth = wide
              ? (width * 0.22).clamp(150.0, 240.0)
              : (width * 0.42).clamp(120.0, 180.0);

          return SingleChildScrollView(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1100),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: horizontalPadding,
                    vertical: 16,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (wide)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildCover(coverWidth, editable: editMode),
                            const SizedBox(width: 24),
                            Expanded(
                              child: _buildFields(
                                context,
                                wide: true,
                                compact: false,
                              ),
                            ),
                          ],
                        )
                      else ...[
                        Center(
                          child: _buildCover(coverWidth, editable: editMode),
                        ),
                        const SizedBox(height: 16),
                        _buildFields(context, wide: false, compact: true),
                      ],
                      const SizedBox(height: 20),
                      Text(
                        loc?.description ?? 'Description: ',
                        style: const TextStyle(fontSize: 20),
                      ),
                      const SizedBox(height: 8),
                      if (!editMode) ...[
                        _buildDescriptionPreview(),
                        if (tags.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Text(
                            loc?.tags ?? 'Tags',
                            style: const TextStyle(fontSize: 18),
                          ),
                          const SizedBox(height: 6),
                          _buildTagsPreview(),
                        ],
                      ] else ...[
                        _buildMarkdownToolbar(context),
                        const SizedBox(height: 10),
                        TextField(
                          key: const Key('editDescriptionField'),
                          controller: _descriptionController,
                          keyboardType: TextInputType.multiline,
                          minLines: 4,
                          maxLines: null,
                          decoration: const InputDecoration(
                            border: OutlineInputBorder(),
                          ),
                          onChanged: (_) => changed = true,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          loc?.tags ?? 'Tags',
                          style: const TextStyle(fontSize: 18),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _tagController,
                          decoration: InputDecoration(
                            labelText: loc?.addTag ?? 'Add a tag',
                            suffixIcon: IconButton(
                              icon: const Icon(Icons.add),
                              onPressed: () {
                                setState(() {
                                  changed = true;
                                  if (_tagController.text.isNotEmpty) {
                                    tags = List.from(tags)
                                      ..add(_tagController.text);
                                  }
                                  _tagController.clear();
                                });
                              },
                            ),
                          ),
                          onSubmitted: (value) {
                            setState(() {
                              if (value.isNotEmpty) {
                                tags = List.from(tags)..add(value);
                                changed = true;
                              }
                              _tagController.clear();
                            });
                          },
                        ),
                        ReorderableListView(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          onReorder: (int oldIndex, int newIndex) {
                            setState(() {
                              if (oldIndex < newIndex) {
                                newIndex -= 1;
                              }
                              changed = true;
                              tags = List.from(
                                tags
                                  ..insert(
                                    newIndex,
                                    tags.removeAt(oldIndex),
                                  ),
                              );
                            });
                          },
                          children: List.generate(tags.length, (index) {
                            final tag = tags[index];
                            return ListTile(
                              key: ValueKey(tag),
                              contentPadding: EdgeInsets.zero,
                              title: Text(tag),
                              trailing: IconButton(
                                icon: const Icon(Icons.delete),
                                onPressed: () {
                                  setState(() {
                                    tags = List.from(tags)..removeAt(index);
                                    changed = true;
                                  });
                                },
                              ),
                            );
                          }),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 12,
                          runSpacing: 8,
                          alignment: WrapAlignment.end,
                          children: [
                            OutlinedButton(
                              key: const Key('editSaveDeviceButton'),
                              onPressed: saveToDevice,
                              child: Text(loc?.saveToDevice ??
                                  'Save to device'),
                            ),
                            if (!offline)
                              FilledButton(
                                key: const Key('editSaveServerButton'),
                                onPressed: saveToServer,
                                child: Text(loc?.saveToServer ??
                                    'Save to server'),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
