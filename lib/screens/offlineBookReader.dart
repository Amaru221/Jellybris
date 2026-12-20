// The purpose of this screen is to allow the user to read the book offline

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:jellybris/providers/fetchCategories.dart';
import 'package:jellybris/providers/themeProvider.dart';
import 'package:jellybris/screens/MainScreens/searchScreen.dart';
import 'package:jellybris/screens/collectionScreen.dart';
import 'package:jellybris/screens/loginScreen.dart';
import 'package:auto_size_text/auto_size_text.dart';
import 'package:fancy_shimmer_image/fancy_shimmer_image.dart';
import 'package:jellybris/screens/infoScreen.dart';
import 'package:isar/isar.dart';
import 'package:isar_flutter_libs/isar_flutter_libs.dart';
import 'package:jellybris/screens/offlineBookReader.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/models/folder.dart';
import 'package:jellybris/models/login.dart';
import 'package:jellybris/services/session_store.dart';
import 'package:jellybris/main.dart';

import 'package:jellybris/l10n/app_localizations.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:jellybris/providers/languageProvider.dart';
import 'package:jellybris/variables.dart';
import 'package:jellybris/widgets/roundedImageWithShadow.dart';

/// Responsive metrics for the offline reader (E3-T3). Pure function so the
/// breakpoints can be tested without initializing platform plugins or Isar.
class OfflineBookLayout {
  final bool compact;
  final double horizontalPadding;
  final double contentWidth;
  final double collectionCardWidth;
  final double collectionHeight;
  final double gridMaxExtent;

  const OfflineBookLayout({
    required this.compact,
    required this.horizontalPadding,
    required this.contentWidth,
    required this.collectionCardWidth,
    required this.collectionHeight,
    required this.gridMaxExtent,
  });
}

const double offlineBookCompactBreakpoint = 600;
const double offlineBookMaxContentWidth = 1280;

OfflineBookLayout offlineBookLayout(double maxWidth) {
  final compact = maxWidth < offlineBookCompactBreakpoint;
  final collectionCardWidth = compact ? 132.0 : 176.0;
  return OfflineBookLayout(
    compact: compact,
    horizontalPadding: compact ? 12.0 : 24.0,
    contentWidth:
        maxWidth > offlineBookMaxContentWidth ? offlineBookMaxContentWidth : maxWidth,
    collectionCardWidth: collectionCardWidth,
    collectionHeight: collectionCardWidth * 1.45,
    gridMaxExtent: compact ? 170.0 : 220.0,
  );
}

class OfflineBookReader extends StatefulWidget {
  SharedPreferences prefs;
  OfflineBookReader({Key? key, required this.prefs}) : super(key: key);

  @override
  _OfflineBookReaderState createState() => _OfflineBookReaderState(prefs);
}

class _OfflineBookReaderState extends State<OfflineBookReader> {
  SharedPreferences prefs;
  _OfflineBookReaderState(this.prefs);

  @override
  void initState() {
    Connectivity()
        .onConnectivityChanged
        .listen((List<ConnectivityResult> status) {
      // if the user is online
      if (status.contains(ConnectivityResult.wifi) ||
          status.contains(ConnectivityResult.mobile) ||
          status.contains(ConnectivityResult.ethernet)) {
        final isar = Isar.getInstance();
        final login = isar?.logins.where().findFirstSync();
        if (login != null &&
            login.serverUrl.isNotEmpty &&
            login.username.isNotEmpty) {
          final url = login.serverUrl;
          final username = login.username;
          // Passwords are no longer stored in Isar; use the in-memory/secure
          // session if available (E10-T3).
          final password = SessionStore.password;
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (context) => MyApp(
                url: url,
                username: username,
                password: password,
                prefs: prefs,
              ),
            ),
          );
        } else {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (context) => LoginScreen(),
            ),
          );
        }
        // go to the login screen
      }
    });
    super.initState();
  }

  @override
  void dispose() {
    super.dispose();
  }

  // create a listener to see if the user is online or offline
  Future<bool> checkConnectivity() async {
    var connectivityResult = await (Connectivity().checkConnectivity());
    if (connectivityResult.contains(ConnectivityResult.none)) {
      return false;
    } else {
      return true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.refresh_rounded),
          tooltip: loc?.refresh ?? "Refresh",
          onPressed: () {
            setState(() {
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(
                  builder: (context) => MyApp(prefs: prefs),
                ),
              );
            });
          },
        ),
        title: Text(loc?.offlineBookReader ?? "Offline Book Reader"),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final layout = offlineBookLayout(constraints.maxWidth);
          final horizontal = layout.horizontalPadding;
          final collectionCardWidth = layout.collectionCardWidth;
          final collectionHeight = layout.collectionHeight;
          final gridMaxExtent = layout.gridMaxExtent;

          return Center(
            child: SizedBox(
              width: layout.contentWidth,
              child: ListView(
                children: <Widget>[
                  const SizedBox(height: 10),
                  FutureBuilder(
                    future: getServerCategoriesOffline(),
                    builder: (context, AsyncSnapshot snapshot) {
                      if (snapshot.connectionState != ConnectionState.done) {
                        return Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: horizontal,
                            vertical: 80,
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: const [
                              Text(
                                "Please wait while we fetch content from the database",
                                style: TextStyle(fontSize: 18),
                                textAlign: TextAlign.center,
                              ),
                              SizedBox(height: 20),
                              CircularProgressIndicator(),
                            ],
                          ),
                        );
                      }
                      if (snapshot.hasError) {
                        logger.e("Error: ${snapshot.error}");
                        logger.e("Stack Trace: ${snapshot.stackTrace}");
                        return Padding(
                          padding: EdgeInsets.all(horizontal),
                          child: Text(
                            (loc?.error ?? "Error") +
                                snapshot.error.toString(),
                            style: const TextStyle(
                              color: Colors.red,
                              fontSize: 18,
                            ),
                          ),
                        );
                      }
                      if (snapshot.data == null) {
                        return Padding(
                          padding: EdgeInsets.all(horizontal),
                          child: Center(
                            child: Text(
                              loc?.noBooks ?? "No books found",
                              style: const TextStyle(fontSize: 20),
                            ),
                          ),
                        );
                      }

                      final entries = snapshot.data.$1 as List<Entry>;
                      final folders = snapshot.data.$2 as List<Folder>;
                      if (entries.isEmpty && folders.isEmpty) {
                        return Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: horizontal,
                            vertical: 48,
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.wifi_off, size: 75),
                              const SizedBox(height: 20),
                              AutoSizeText(
                                loc?.noContent ??
                                    "I'm sorry but you havent downloaded any content yet.",
                                textAlign: TextAlign.center,
                                style: const TextStyle(fontSize: 20),
                                maxFontSize: 30,
                                minFontSize: 10,
                                maxLines: 3,
                              ),
                              const SizedBox(height: 10),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 15),
                                child: AutoSizeText(
                                  loc?.noContent2 ??
                                      "If you have not connected to the internet, please connect to the internet and click the refresh button in the top left corner of the screen.",
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 18,
                                    color: Colors.grey,
                                    height: 1.25,
                                  ),
                                  maxFontSize: 26,
                                  minFontSize: 10,
                                  maxLines: 4,
                                ),
                              ),
                            ],
                          ),
                        );
                      }

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (folders.isNotEmpty) ...[
                            Padding(
                              padding: EdgeInsets.symmetric(
                                  horizontal: horizontal),
                              child: Text(
                                loc?.collections ?? "Collections",
                                style: const TextStyle(
                                  fontSize: 28,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            SizedBox(
                              width: double.infinity,
                              height: collectionHeight,
                              child: ListView.builder(
                                padding:
                                    EdgeInsets.symmetric(horizontal: horizontal),
                                scrollDirection: Axis.horizontal,
                                itemCount: folders.length,
                                itemBuilder: (context, index) {
                                  final folder = folders[index];
                                  return Padding(
                                    padding: const EdgeInsets.only(right: 10),
                                    child: SizedBox(
                                      width: collectionCardWidth,
                                      child: Card(
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: InkWell(
                                          borderRadius:
                                              BorderRadius.circular(8),
                                          onTap: () async {
                                            logger.i("tapped");
                                            await Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                builder: (context) =>
                                                    collectionScreen(
                                                  folderId: folder.id,
                                                  name: folder.name,
                                                  image: folder.image,
                                                  bookIds: folder.bookIds,
                                                ),
                                              ),
                                            );
                                          },
                                          child: Padding(
                                            padding: const EdgeInsets.all(8),
                                            child: Column(
                                              children: <Widget>[
                                                Expanded(
                                                  child: Container(
                                                    decoration: BoxDecoration(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              8),
                                                      boxShadow: [
                                                        BoxShadow(
                                                          color: Colors.black
                                                              .withOpacity(0.35),
                                                          spreadRadius: 2,
                                                          blurRadius: 6,
                                                          offset:
                                                              const Offset(0, 3),
                                                        ),
                                                      ],
                                                    ),
                                                    child:
                                                        RoundedImageWithShadow(
                                                      imageUrl: folder.image,
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(height: 6),
                                                AutoSizeText(
                                                  folder.name,
                                                  textAlign: TextAlign.center,
                                                  maxLines: 2,
                                                  minFontSize: 9,
                                                  style: const TextStyle(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                            const SizedBox(height: 16),
                            Padding(
                              padding:
                                  EdgeInsets.symmetric(horizontal: horizontal),
                              child: const Divider(height: 5, thickness: 2),
                            ),
                          ],
                          if (entries.isNotEmpty) ...[
                            Padding(
                              padding: EdgeInsets.symmetric(
                                  horizontal: horizontal),
                              child: Text(
                                loc?.library ?? "Library",
                                style: const TextStyle(
                                  fontSize: 28,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            GridView.builder(
                              padding:
                                  EdgeInsets.symmetric(horizontal: horizontal),
                              physics: const NeverScrollableScrollPhysics(),
                              shrinkWrap: true,
                              addAutomaticKeepAlives: true,
                              itemCount: entries.length,
                              gridDelegate:
                                  SliverGridDelegateWithMaxCrossAxisExtent(
                                maxCrossAxisExtent: gridMaxExtent,
                                mainAxisSpacing: 10,
                                crossAxisSpacing: 10,
                                childAspectRatio: 0.64,
                              ),
                              itemBuilder: (context, index) {
                                final entry = entries[index];
                                return StatefulBuilder(
                                  builder: (context, setCardState) {
                                    return Card(
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(10),
                                        onTap: () async {
                                          final result = await Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (context) => InfoScreen(
                                                entry: entry,
                                                offline: true,
                                              ),
                                            ),
                                          );
                                          logger.d(result);
                                          if (result != null) {
                                            setCardState(() {
                                              entry.isFavorited = result.$1;
                                            });
                                          }
                                        },
                                        child: Padding(
                                          padding: const EdgeInsets.all(8),
                                          child: Column(
                                            children: <Widget>[
                                              Expanded(
                                                flex: 5,
                                                child: Stack(
                                                  alignment:
                                                      Alignment.center,
                                                  children: <Widget>[
                                                    Container(
                                                      decoration: BoxDecoration(
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(8),
                                                        boxShadow: [
                                                          BoxShadow(
                                                            color: Theme.of(
                                                                    context)
                                                                .shadowColor
                                                                .withOpacity(
                                                                    0.4),
                                                            spreadRadius: 2,
                                                            blurRadius: 6,
                                                            offset:
                                                                const Offset(
                                                                    0, 3),
                                                          ),
                                                        ],
                                                      ),
                                                      child:
                                                          RoundedImageWithShadow(
                                                        imageUrl:
                                                            entry.imagePath,
                                                      ),
                                                    ),
                                                    if (entry.isFavorited)
                                                      Positioned(
                                                        bottom: 0,
                                                        right: 0,
                                                        child: Container(
                                                          decoration:
                                                              BoxDecoration(
                                                            color: Theme.of(
                                                                    context)
                                                                .primaryColor
                                                                .withOpacity(
                                                                    0.8),
                                                            borderRadius:
                                                                BorderRadius
                                                                    .circular(
                                                                        100),
                                                          ),
                                                          child: const Padding(
                                                            padding:
                                                                EdgeInsets.all(
                                                                    5),
                                                            child: Icon(
                                                              Icons.favorite,
                                                              color:
                                                                  Colors.red,
                                                              size: 18,
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                  ],
                                                ),
                                              ),
                                              const SizedBox(height: 6),
                                              Expanded(
                                                flex: 2,
                                                child: AutoSizeText(
                                                  entry.title,
                                                  maxLines: 2,
                                                  minFontSize: 9,
                                                  textAlign: TextAlign.center,
                                                  style: const TextStyle(
                                                    fontSize: 14,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                              ),
                                              if (entry.releaseDate != "null")
                                                Text(
                                                  entry.releaseDate,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontSize: 11,
                                                    fontStyle: FontStyle.italic,
                                                    color: Colors.grey,
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                );
                              },
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
