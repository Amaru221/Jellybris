// The purpose of this screen is to allow the user to read the book offline

import 'dart:async';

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
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:jellybris/models/entry.dart';
import 'package:jellybris/models/folder.dart';
import 'package:jellybris/models/login.dart';
import 'package:jellybris/services/session_store.dart';

import 'package:jellybris/l10n/l10n.dart';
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
  final SharedPreferences prefs;

  /// Called when connectivity is restored or the user refreshes while online.
  /// When null, the screen replaces itself with the login screen (never with a
  /// nested MyApp/MaterialApp).
  final VoidCallback? onOnline;

  /// Allows opening the login screen even while the offline reader is shown
  /// (e.g. to connect to another reachable server).
  final VoidCallback? onOpenLogin;

  /// Injectable hooks for tests (default to Isar/Connectivity).
  final Future<(List<Entry>, List<Folder>)> Function()? contentLoader;
  final Future<bool> Function()? connectivityChecker;
  final Stream<List<ConnectivityResult>>? connectivityStream;

  const OfflineBookReader({
    Key? key,
    required this.prefs,
    this.onOnline,
    this.onOpenLogin,
    this.contentLoader,
    this.connectivityChecker,
    this.connectivityStream,
  }) : super(key: key);

  @override
  State<OfflineBookReader> createState() => _OfflineBookReaderState();
}

class _OfflineBookReaderState extends State<OfflineBookReader> {
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  late Future<(List<Entry>, List<Folder>)> _contentFuture;
  bool _onlineNavigationStarted = false;

  @override
  void initState() {
    super.initState();
    _contentFuture = _loadContent();
    final stream =
        widget.connectivityStream ?? Connectivity().onConnectivityChanged;
    _connectivitySubscription = stream.listen((status) {
      if (_isOnlineStatus(status)) _handleOnline();
    });
  }

  @override
  void dispose() {
    _connectivitySubscription?.cancel();
    _connectivitySubscription = null;
    super.dispose();
  }

  Future<(List<Entry>, List<Folder>)> _loadContent() {
    final loader = widget.contentLoader ?? getServerCategoriesOffline;
    return loader();
  }

  bool _isOnlineStatus(List<ConnectivityResult> status) =>
      status.isNotEmpty && !status.contains(ConnectivityResult.none);

  Future<bool> _checkConnectivity() async {
    try {
      final checker = widget.connectivityChecker;
      if (checker != null) return checker();
      final result = await Connectivity().checkConnectivity();
      return _isOnlineStatus(result);
    } catch (_) {
      return false;
    }
  }

  void _handleOnline() {
    if (!mounted) return;
    final callback = widget.onOnline;
    if (callback != null) {
      callback();
      return;
    }
    if (_onlineNavigationStarted) return;
    _onlineNavigationStarted = true;
    unawaited(_openLoginScreen());
  }

  Future<void> _openLoginScreen() async {
    if (!mounted) return;
    final isar = Isar.getInstance();
    final login = isar?.logins.where().findFirstSync();
    Widget next;
    if (login != null &&
        login.serverUrl.isNotEmpty &&
        login.username.isNotEmpty) {
      next = LoginScreen(
        url: login.serverUrl,
        username: login.username,
        // Passwords are no longer stored in Isar; use the secure session.
        password: SessionStore.password,
      );
    } else {
      next = const LoginScreen();
    }
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => next),
    );
  }

  Future<void> _refresh() async {
    if (!mounted) return;
    setState(() {
      _contentFuture = _loadContent();
    });
    final online = await _checkConnectivity();
    if (!mounted) return;
    if (online) _handleOnline();
  }

  @override
  Widget build(BuildContext context) {
    final loc = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          key: const Key('offlineRefreshButton'),
          icon: const Icon(Icons.refresh_rounded),
          tooltip: loc?.refresh ?? "Refresh",
          onPressed: _refresh,
        ),
        title: Text(loc?.offlineBookReader ?? "Offline Book Reader"),
        actions: [
          IconButton(
            key: const Key('offlineOpenLoginButton'),
            icon: const Icon(Icons.login_rounded),
            tooltip: loc?.connect ?? 'Connect',
            onPressed: () {
              final callback = widget.onOpenLogin;
              if (callback != null) {
                callback();
              } else {
                unawaited(_openLoginScreen());
              }
            },
          ),
        ],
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
                  FutureBuilder<(List<Entry>, List<Folder>)>(
                    future: _contentFuture,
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
