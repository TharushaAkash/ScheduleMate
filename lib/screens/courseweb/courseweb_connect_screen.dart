import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../providers/courseweb_auth_provider.dart';
import '../../providers/courseweb_assignment_provider.dart';
import '../../providers/courseweb_notification_provider.dart';
import '../../services/courseweb/courseweb_auth_service.dart';
import '../../services/courseweb/courseweb_session_service.dart';

// Design tokens
const _bgDark      = Color(0xFF080B1A);
const _cardDark    = Color(0xFF151829);
const _primary     = Color(0xFF7C5CFF);
const _teal        = Color(0xFF00D4AA);

class CourseWebConnectScreen extends StatefulWidget {
  const CourseWebConnectScreen({super.key});

  @override
  State<CourseWebConnectScreen> createState() => _CourseWebConnectScreenState();
}

class _CourseWebConnectScreenState extends State<CourseWebConnectScreen> {
  InAppWebViewController? _controller;
  double _progress = 0;
  bool _verifying = false;
  String? _errorMessage;
  String? _currentUrl;

  Future<void> _checkLoginStatus(String url) async {
    if (_verifying) return;
    _currentUrl = url;

    // Detect landing on CourseWeb authenticated pages
    final uri = Uri.tryParse(url);
    if (uri == null) return;

    final isCourseWeb = uri.host.contains('courseweb.sliit.lk');
    final isNotLogin = !uri.path.contains('/login/');
    final isNotO365 = !url.contains('login.microsoftonline.com') && !url.contains('login.live.com');

    if (isCourseWeb && isNotLogin && isNotO365) {
      setState(() => _verifying = true);
      String? pageHtml;
      try {
        pageHtml = await _controller?.getHtml();
      } catch (_) {}

      final verified = await CourseWebAuthService.instance.verifyAuthentication(
        currentUrl: url,
        pageHtml: pageHtml,
      );

      if (verified && mounted) {
        final authProvider = context.read<CourseWebAuthProvider>();
        await authProvider.onLoginSuccess();
        if (mounted) {
          // Trigger sync
          context.read<CourseWebAssignmentProvider>().syncAssignments();
          context.read<CourseWebNotificationProvider>().syncNotifications();
          Navigator.of(context).pop(true);
        }
      } else {
        if (mounted) {
          setState(() => _verifying = false);
        }
      }
    }
  }

  Future<void> _openExternal() async {
    final uri = Uri.parse(CourseWebSessionService.loginUrl);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open external browser.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? _bgDark : const Color(0xFFF8F7FF),
      appBar: AppBar(
        title: Text(
          'Connect CourseWeb',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w700, fontSize: 18),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.open_in_browser_rounded),
            tooltip: 'Open in browser',
            onPressed: _openExternal,
          ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Reload',
            onPressed: () {
              setState(() => _errorMessage = null);
              _controller?.reload();
            },
          ),
        ],
      ),
      body: Stack(
        children: [
          Column(
            children: [
              if (_progress < 1 && !_verifying)
                LinearProgressIndicator(
                  value: _progress,
                  minHeight: 3,
                  backgroundColor: Colors.transparent,
                  valueColor: const AlwaysStoppedAnimation<Color>(_primary),
                ),
              if (_errorMessage != null)
                Expanded(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.error_outline_rounded, size: 56, color: Colors.redAccent),
                          const SizedBox(height: 16),
                          Text(
                            _errorMessage!,
                            textAlign: TextAlign.center,
                            style: GoogleFonts.poppins(fontSize: 14),
                          ),
                          const SizedBox(height: 20),
                          FilledButton.icon(
                            onPressed: () {
                              setState(() => _errorMessage = null);
                              _controller?.reload();
                            },
                            icon: const Icon(Icons.refresh_rounded),
                            label: const Text('Try Again'),
                            style: FilledButton.styleFrom(backgroundColor: _primary),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              else
                Expanded(
                  child: InAppWebView(
                    initialUrlRequest: URLRequest(url: WebUri(CourseWebSessionService.loginUrl)),
                    initialSettings: InAppWebViewSettings(
                      userAgent:
                          'Mozilla/5.0 (Linux; Android 10; K) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/128.0.0.0 Mobile Safari/537.36',
                      useShouldOverrideUrlLoading: true,
                      javaScriptEnabled: true,
                      domStorageEnabled: true,
                      databaseEnabled: true,
                      thirdPartyCookiesEnabled: true,
                      sharedCookiesEnabled: true,
                      allowFileAccess: true,
                      allowContentAccess: true,
                      cacheEnabled: true,
                    ),
                    onWebViewCreated: (controller) => _controller = controller,
                    onLoadStart: (controller, url) {
                      setState(() {
                        _errorMessage = null;
                        _currentUrl = url?.toString();
                      });
                    },
                    shouldOverrideUrlLoading: (controller, navigationAction) async {
                      return NavigationActionPolicy.ALLOW;
                    },
                    onReceivedServerTrustAuthRequest: (controller, challenge) async {
                      return ServerTrustAuthResponse(action: ServerTrustAuthResponseAction.PROCEED);
                    },
                    onLoadStop: (controller, url) async {
                      if (url != null) {
                        setState(() => _currentUrl = url.toString());
                        await _checkLoginStatus(url.toString());
                      }
                    },
                    onProgressChanged: (controller, progress) {
                      setState(() => _progress = progress / 100);
                    },
                    onReceivedError: (controller, request, error) {
                      if (request.isForMainFrame ?? true) {
                        setState(() {
                          _errorMessage = '${error.description} (${error.type})';
                        });
                      }
                    },
                  ),
                ),
            ],
          ),
          if (!_verifying && _currentUrl != null && _currentUrl!.contains('sliit.lk') && !_currentUrl!.contains('microsoftonline'))
            Positioned(
              bottom: 20,
              left: 20,
              right: 20,
              child: SafeArea(
                child: FilledButton.icon(
                  onPressed: () {
                    if (_currentUrl != null) {
                      _checkLoginStatus(_currentUrl!);
                    }
                  },
                  icon: const Icon(Icons.check_circle_outline_rounded),
                  label: const Text('I\'m Logged In — Continue', style: TextStyle(fontWeight: FontWeight.w700)),
                  style: FilledButton.styleFrom(
                    backgroundColor: _teal,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ),
            ),
          if (_verifying)
            Container(
              color: Colors.black.withOpacity(0.7),
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
                  decoration: BoxDecoration(
                    color: isDark ? _cardDark : Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: _primary.withOpacity(0.3)),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(valueColor: AlwaysStoppedAnimation<Color>(_teal)),
                      const SizedBox(height: 20),
                      Text(
                        'Verifying CourseWeb Session...',
                        style: GoogleFonts.poppins(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Confirming your authenticated access',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: Colors.white54,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
