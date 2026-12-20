// the purpose of this file is to fetch books from the database to be displayed in the app

import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tentacle/tentacle.dart';
import 'package:built_collection/built_collection.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

// database imports
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/models/folder.dart';
import 'package:isar/isar.dart';
import 'package:jellybris/services/session_store.dart';
import 'package:jellybris/variables.dart';

// get comics
Future<void> getComics(String comicsId) async {
  logger.d('getting comics');
  final prefs = await SharedPreferences.getInstance();
  final token = SessionStore.tokenFromPreferences(prefs);
  final url = prefs.getString('server');
  final userId = prefs.getString('UserId');
  final client = prefs.getString('client');
  final device = prefs.getString('device');
  final deviceId = prefs.getString('deviceId');
  final version = prefs.getString('version');
  prefs.setString('comicsId', comicsId);
  // '$url/Users/$userId/Items?StartIndex=0&Fields=PrimaryImageAspectRatio,SortName,Path,SongCount,ChildCount,MediaSourceCount,Tags,Overview,ParentId&ImageTypeLimit=1&ParentId=$comicsId&Recursive=true&SortBy=SortName&SortOrder=Ascending'),
  var headers = {
    'Accept': 'application/json',
    'Connection': 'keep-alive',
    'Accept-Language': 'en-US,en;q=0.5',
    'Accept-Encoding': 'gzip, deflate',
    'Authorization':
        'MediaBrowser Client="$client", Device="$device", DeviceId="$deviceId", Version="$version", Token="$token"',
  };
  // make a built list of the fields

  BuiltList<ItemFields> fieldsList = BuiltList<ItemFields>([
    ItemFields.sortName,
    ItemFields.path,
    ItemFields.childCount,
    ItemFields.mediaSourceCount,
    ItemFields.tags,
    ItemFields.overview,
    ItemFields.parentId,
    ItemFields.genres,
    ItemFields.people,
    ItemFields.productionLocations,
    ItemFields.studios,
  ]);

  // turn into built list
  final api = Tentacle(basePathOverride: url).getLibraryApi();
  Response<BaseItemDtoQueryResult>? response;
  bool useSentry = prefs.getBool('useSentry') ?? false;
  try {
    response = await api.getItems(
      userId: userId!,
      headers: headers,
      startIndex: 0,
      fields: fieldsList,
      imageTypeLimit: 1,
      parentId: comicsId,
      recursive: true,
      sortBy: BuiltList<ItemSortBy>([ItemSortBy.isFolder, ItemSortBy.sortName]),
      sortOrder: BuiltList<SortOrder>([SortOrder.ascending]),
    );
  } catch (e, s) {
    if (useSentry) await Sentry.captureException(e, stackTrace: s);
    logger.e(e);
  }
  BuiltList<BaseItemDto> responseData = response?.data?.items ?? BuiltList();

  logger.d("Now saving comics to database");

  final isar = Isar.getInstance();
  // get entries from the database
  try {
    final entries = await isar!.entrys.where().idEqualTo(comicsId).findAll();
    logger.d("entries: $entries");
    logger.d("entries length: ${entries.length}");
  } catch (e, s) {
    if (useSentry) await Sentry.captureException(e, stackTrace: s);
    logger.e(e.toString());
  }

  logger.d("got box");
  final entries = await isar!.entrys.where().findAll();
  logger.d("got entries");

  // List<Map<String, dynamic>> comics = [];
  responseData.forEach((element) {
    final people = element.people?.toList() ?? const <BaseItemPerson>[];
    final authorNames = <String>[];
    final authorIds = <String>[];
    for (final person in people) {
      final name = person.name?.trim() ?? '';
      if (name.isNotEmpty && !authorNames.contains(name)) {
        authorNames.add(name);
      }
      final personId = person.id?.trim() ?? '';
      if (personId.isNotEmpty && !authorIds.contains(personId)) {
        authorIds.add(personId);
      }
    }
    Entry entry = Entry(
      id: element.id ?? '',
      title: element.name ?? '',
      imagePath: (element.imageTags != null && element.imageTags!['Primary'] != null)
          ? '$url/Items/${element.id}/Images/Primary?&quality=90&Tag=${element.imageTags!['Primary']}'
          : 'Asset',
      releaseDate: element.productionYear?.toString() ?? 'null',
      path: element.path ?? '',
      description: element.overview ?? '',
      url: url ?? '',
      rating: element.communityRating ?? -1,
      type: element.isFolder != null && element.isFolder != false
          ? EntryType.folder
          : EntryType.book,
      tags: element.tags != null ? element.tags!.toList() : [],
      genres: element.genres != null ? element.genres!.toList() : const [],
      language: element.originalLanguage ?? '',
      seriesName: element.seriesName ?? '',
      authors: authorNames,
      authorIds: authorIds,
      parentId: element.parentId ?? '',
      isFavorited: element.userData?.isFavorite ?? false,
      downloaded: false,
    );
    List<String> bookFileTypes = ['pdf', 'epub', 'mobi', 'azw3', 'kpf'];
    List<String> comicFileTypes = ['cbz', 'cbr', 'zip', 'rar'];
    List<String> audioFileTypes = [
      'flac',
      'mpga',
      'mp3',
      'm3u',
      'm3u8',
      'm4a',
      'm4b',
      'wav',
    ];

    String entryPath = element.path.toString().toLowerCase();
    final String entryExt = entryPath.contains('.')
        ? entryPath.substring(entryPath.lastIndexOf('.') + 1)
        : '';
    // check if its a book, comic, or audiobook
    if (element.type.toString().toLowerCase() == 'folder') {
      entry.type = EntryType.folder;
    } else if (bookFileTypes.contains(entryExt)) {
      entry.type = EntryType.book;
    } else if (comicFileTypes.contains(entryExt)) {
      entry.type = EntryType.comic;
    } else if (audioFileTypes.contains(entryExt)) {
      entry.type = EntryType.audiobook;
    } else if (element.mediaType != null &&
        element.mediaType.toString().toLowerCase().contains('audio')) {
      entry.type = EntryType.audiobook;
    }

    entries.indexWhere((element1) {
      if (element1.id == entry.id) {
        entry.isarId = element1.isarId;
        entry.downloaded = element1.downloaded;
        entry.progress = element1.progress;
        entry.folderPath = element1.folderPath;
        entry.filePath = element1.filePath;
        entry.epubCfi = element1.epubCfi;
        entry.pageNum = element1.pageNum;
        entry.authorCountries = List<String>.of(element1.authorCountries);
        if (entry.language.isEmpty) entry.language = element1.language;
        if (entry.seriesName.isEmpty) entry.seriesName = element1.seriesName;
        if (entry.genres.isEmpty) entry.genres = List<String>.of(element1.genres);
        if (entry.authors.isEmpty) entry.authors = List<String>.of(element1.authors);
        if (entry.authorIds.isEmpty) {
          entry.authorIds = List<String>.of(element1.authorIds);
        }
        // Preserve the user's own rating (achievements ratings blob) instead of
        // overwriting it with Jellyfin's community rating on every refresh.
        try {
          final rawRatings = prefs.getString('achievementRatings:v1');
          if (rawRatings != null && rawRatings.isNotEmpty) {
            final decoded = jsonDecode(rawRatings);
            if (decoded is Map && decoded.containsKey(entry.id)) {
              final data = decoded[entry.id];
              if (data is Map && data['rating'] is num) {
                entry.rating = (data['rating'] as num).toDouble();
              }
            }
          }
        } catch (_) {}

        return true;
      } else {
        return false;
      }
    });
    entries.add(entry);
  });
  await isar.writeTxn(() async {
    await isar.entrys.putAll(entries);
  });
  if (url != null && userId != null) {
    unawaited(_enrichAuthorCountries(
      url: url,
      userId: userId,
      headers: headers,
      entries: entries,
      isar: isar,
      prefs: prefs,
    ));
  }

  // update folders
  await updateFolders();
}

/// Best-effort author country resolution from the Jellyfin Person item
/// (`ProductionLocations`) cached in SharedPreferences for achievements.
Future<void> _enrichAuthorCountries({
  required String url,
  required String userId,
  required Map<String, String> headers,
  required List<Entry> entries,
  required Isar isar,
  required SharedPreferences prefs,
}) async {
  try {
    final raw = prefs.getString('achievementAuthorCountries:v1');
    final cache = <String, String>{};
    if (raw != null && raw.isNotEmpty) {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        decoded.forEach((key, value) {
          if (value != null && '$value'.trim().isNotEmpty) {
            cache[key.toString()] = '$value'.trim();
          }
        });
      }
    }
    final dio = Dio();
    var cacheChanged = false;
    final entriesChanged = <Entry>[];
    for (final entry in entries) {
      if (entry.authorIds.isEmpty) continue;
      final countries = <String>{...entry.authorCountries};
      for (final personId in entry.authorIds) {
        var country = cache[personId];
        if (country == null) {
          try {
            final response = await dio.get<dynamic>(
              '$url/Users/$userId/Items/$personId',
              options: Options(headers: headers),
            );
            final data = response.data;
            if (data is Map) {
              final locations = data['ProductionLocations'] ??
                  data['productionLocations'];
              if (locations is List && locations.isNotEmpty) {
                country = '${locations.first}'.trim();
                if (country.isNotEmpty) {
                  cache[personId] = country;
                  cacheChanged = true;
                }
              }
            }
          } catch (_) {
            // Missing metadata is expected for many authors; ignore.
          }
        }
        if (country != null && country.isNotEmpty) countries.add(country);
      }
      if (countries.length != entry.authorCountries.length) {
        entry.authorCountries = countries.toList();
        entriesChanged.add(entry);
      }
    }
    if (cacheChanged) {
      await prefs.setString('achievementAuthorCountries:v1', jsonEncode(cache));
    }
    if (entriesChanged.isNotEmpty) {
      await isar.writeTxn(() async {
        await isar.entrys.putAll(entriesChanged);
      });
    }
  } catch (_) {
    // Best effort only.
  }
}

Future<void> updateFolders() async {
  final isar = Isar.getInstance();
  List<Entry> entryFolders =
      await isar!.entrys.filter().typeEqualTo(EntryType.folder).findAll();
  List<Entry> entrys = await isar.entrys.where().findAll();
  List<Folder> folders = [];
  folders = await isar.folders.where().findAll();
  // check if any folders are missing
  for (Entry e in entryFolders) {
    if (folders.indexWhere((element) => element.id == e.id) == -1) {
      // add folder
      Folder folder = Folder(
        id: e.id,
        name: e.title,
        image: e.imagePath,
      );
      folders.add(folder);
    }
  }
  // add entrys to folders
  for (Entry e in entrys) {
    folders.indexWhere((element) {
      if (element.id == e.parentId) {
        // make sure its not already in the list
        List<String> updatedBookIds = List.from(element.bookIds);
        if (updatedBookIds.indexWhere((element) => element == e.id) == -1) {
          updatedBookIds.add(e.id);
        }
        element.bookIds = updatedBookIds;

        return true;
      } else {
        return false;
      }
    });
  }

  await isar.writeTxn(() async {
    await isar.folders.putAll(folders);
  });
}

Map<String, String> getHeaders(
  String url,
  String client,
  String device,
  String deviceId,
  String version,
  String token,
) {
  var uri = Uri.parse(url);
  var headers = {
    'Accept': 'application/json',
    'Accept-Language': 'en-US,en;q=0.5',
    'Accept-Encoding': 'gzip, deflate',
    'Authorization':
        'MediaBrowser Client="$client", Device="$device", DeviceId="$deviceId", Version="$version", Token="$token"',
    'Connection': 'keep-alive',
  };

  if (uri.scheme == "https") {
    headers.addAll({
      'Host': uri.host,
      'Sec-Fetch-Dest': 'empty',
      'Sec-Fetch-Mode': 'cors',
      'Sec-Fetch-Site': 'same-origin',
    });
  }

  return headers;
}
