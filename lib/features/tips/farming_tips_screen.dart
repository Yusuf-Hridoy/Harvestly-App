import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import '../../app/app_colors.dart';
import '../../app/app_routes.dart';
import '../../app/app_theme.dart';
import '../../shared/logic/back_navigation.dart';
import '../../shared/testing/test_id_wrapper.dart';
import '../../shared/testing/test_ids.dart';
import '../../shared/widgets/app_snackbar.dart';

/// Farming tips: web pages shown inside Harvestly.
///
/// The articles are bundled with the app, so they open with no internet and
/// always say the same thing. One link goes to a real website, which is how
/// the offline error can be tried out.
class FarmingTipsScreen extends StatefulWidget {
  const FarmingTipsScreen({super.key, this.startUrl});

  /// A public page to open instead of the bundled index, such as the
  /// Open-Meteo credit from the Forecast screen.
  final String? startUrl;

  /// The bundled page the screen starts on.
  static const String indexAsset = 'assets/tips/index.html';

  /// The websites that may open in here. Anything else is refused.
  ///
  /// en.wikipedia.org is the "Read more" link in the tomato article.
  /// open-meteo.com is the credit the Forecast screen has to show.
  static const Set<String> allowedHosts = <String>{
    'en.wikipedia.org',
    'open-meteo.com',
  };

  /// Said when a page tries to open an address not on the list.
  static const String blockedMessage = "This link can't open here.";

  /// Shown instead of the page when it could not be loaded.
  static const String errorMessage = 'This page needs the internet.';

  /// The small line under the title on a page that is not bundled.
  static const String publicPageNote = 'Opens a public web page';

  /// Whether an address is one of the bundled pages.
  ///
  /// A Flutter asset is served from the app's own files, so its address
  /// starts with `file:`.
  static bool isBundled(String url) => url.startsWith('file:');

  /// Whether the screen may open this address.
  static bool mayOpen(String url) {
    if (isBundled(url)) return true;
    final Uri? uri = Uri.tryParse(url);
    if (uri == null) return false;
    return uri.scheme == 'https' && allowedHosts.contains(uri.host);
  }

  @override
  State<FarmingTipsScreen> createState() => _FarmingTipsScreenState();
}

class _FarmingTipsScreenState extends State<FarmingTipsScreen> {
  late final WebViewController _web;

  String _title = 'Farming tips';
  String _url = '';
  int _progress = 100;
  bool _failed = false;
  bool _canGoBack = false;
  bool _canGoForward = false;

  @override
  void initState() {
    super.initState();
    // Appium needs the WebView context to switch into it. A real app would
    // only turn this on in a test build; Harvestly is a practice app, so it
    // is on everywhere.
    if (Platform.isAndroid) AndroidWebViewController.enableDebugging(true);

    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onProgress: (int amount) => setState(() => _progress = amount),
          onPageStarted: (String url) => setState(() {
            _url = url;
            _failed = false;
          }),
          onPageFinished: (String url) async {
            final String? title = await _web.getTitle();
            final bool back = await _web.canGoBack();
            final bool forward = await _web.canGoForward();
            if (!mounted) return;
            setState(() {
              _url = url;
              // A page that failed still "finishes", with the WebView's own
              // error title ("Webpage not available"). The title then stays
              // the one the reader came from, which is the page they still
              // see behind the app's own message.
              _title = (title == null || title.isEmpty || _failed)
                  ? _title
                  : title;
              _canGoBack = back;
              _canGoForward = forward;
              _progress = 100;
            });
          },
          onWebResourceError: (WebResourceError error) {
            // Only the page itself matters. A picture that did not load is
            // not worth hiding the whole article for.
            if (error.isForMainFrame == false) return;
            setState(() => _failed = true);
          },
          onNavigationRequest: (NavigationRequest request) {
            if (FarmingTipsScreen.mayOpen(request.url)) {
              return NavigationDecision.navigate;
            }
            AppSnackbar.show(context, FarmingTipsScreen.blockedMessage);
            return NavigationDecision.prevent;
          },
        ),
      );
    _openStart();
  }

  void _openStart() {
    final String? url = widget.startUrl;
    if (url == null) {
      _web.loadFlutterAsset(FarmingTipsScreen.indexAsset);
    } else {
      _web.loadRequest(Uri.parse(url));
    }
  }

  /// Drops the error and loads the bundled index again.
  ///
  /// The screen is already on its own route, so moving to that route again
  /// would change nothing: the web view has to be told itself.
  void _backToIndex() {
    setState(() {
      _failed = false;
      _progress = 0;
    });
    _web.loadFlutterAsset(FarmingTipsScreen.indexAsset);
  }

  /// The Android back button goes back in the page first, then leaves.
  Future<void> _back() async {
    if (await _web.canGoBack()) {
      await _web.goBack();
      return;
    }
    if (mounted) BackTo.popOr(context, AppRoutes.more);
  }

  Future<void> _retry() async {
    setState(() => _failed = false);
    await _web.reload();
  }

  /// The web view itself.
  ///
  /// On Android it is drawn with hybrid composition. The faster way of
  /// drawing it keeps old pixels when the view is resized: when the offline
  /// bar pushed the page down, a strip of the tab bar stayed behind inside
  /// the page until something made it redraw.
  Widget get _webView {
    if (!Platform.isAndroid) return WebViewWidget(controller: _web);
    return WebViewWidget.fromPlatformCreationParams(
      params: AndroidWebViewWidgetCreationParams(
        controller: _web.platform,
        displayWithHybridComposition: true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppColorSet colors = context.colors;
    final bool loading = _progress < 100;

    return PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (didPop) return;
        _back();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: TestId(
            TestIds.tipsCloseButton,
            merge: true,
            child: IconButton(
              tooltip: 'Close',
              onPressed: () => BackTo.popOr(context, AppRoutes.more),
              icon: const Icon(Icons.close_rounded),
            ),
          ),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TestId(TestIds.tipsTitleText, child: Text(_title)),
              if (_url.isNotEmpty && !FarmingTipsScreen.isBundled(_url))
                TestId(
                  TestIds.tipsPublicNoteText,
                  child: Text(
                    FarmingTipsScreen.publicPageNote,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: colors.textMuted),
                  ),
                ),
            ],
          ),
          actions: <Widget>[
            TestId(
              TestIds.tipsBackButton,
              merge: true,
              child: IconButton(
                tooltip: 'Back',
                onPressed: _canGoBack ? () => _web.goBack() : null,
                icon: const Icon(Icons.arrow_back_rounded),
              ),
            ),
            TestId(
              TestIds.tipsForwardButton,
              merge: true,
              child: IconButton(
                tooltip: 'Forward',
                onPressed: _canGoForward ? () => _web.goForward() : null,
                icon: const Icon(Icons.arrow_forward_rounded),
              ),
            ),
            TestId(
              TestIds.tipsReloadButton,
              merge: true,
              child: IconButton(
                tooltip: 'Reload',
                onPressed: () => _web.reload(),
                icon: const Icon(Icons.refresh_rounded),
              ),
            ),
            const SizedBox(width: 4),
          ],
        ),
        body: TestId(
          TestIds.tipsScreen,
          container: true,
          child: Column(
            children: <Widget>[
              SizedBox(
                height: 3,
                child: loading
                    ? TestId(
                        TestIds.tipsProgressBar,
                        container: true,
                        child: LinearProgressIndicator(
                          value: _progress / 100,
                          color: colors.secondary,
                          backgroundColor: colors.secondarySoft,
                        ),
                      )
                    : null,
              ),
              Expanded(
                child: _failed
                    ? _ErrorPage(onRetry: _retry, onBackToTips: _backToIndex)
                    : TestId(
                        TestIds.tipsWebview,
                        container: true,
                        child: _webView,
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Harvestly's own message when a page could not be loaded.
class _ErrorPage extends StatelessWidget {
  const _ErrorPage({required this.onRetry, required this.onBackToTips});

  final VoidCallback onRetry;

  /// Drops the error and loads the bundled index again.
  final VoidCallback onBackToTips;

  @override
  Widget build(BuildContext context) {
    final AppColorSet colors = context.colors;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.all(AppSizes.screenPadding),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Icon(Icons.wifi_off_rounded, size: 48, color: colors.textMuted),
          const SizedBox(height: 16),
          TestId(
            TestIds.tipsErrorText,
            child: Text(
              FarmingTipsScreen.errorMessage,
              textAlign: TextAlign.center,
              style: textTheme.titleMedium,
            ),
          ),
          const SizedBox(height: 20),
          TestId(
            TestIds.tipsErrorRetryButton,
            merge: true,
            child: FilledButton(
              onPressed: onRetry,
              child: const Text('Try again'),
            ),
          ),
          const SizedBox(height: 10),
          TestId(
            TestIds.tipsErrorHomeButton,
            merge: true,
            child: TextButton(
              onPressed: onBackToTips,
              child: const Text('Back to tips'),
            ),
          ),
        ],
      ),
    );
  }
}
