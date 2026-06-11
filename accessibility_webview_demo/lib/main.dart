import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';

const String _setuSandboxUrl =
    'https://billpe-sandbox.setu.co/landing/1328556308571358321';
    //'http://localhost:3001/landing/1938060168554087433';
const MethodChannel _downloadChannel = MethodChannel('receipt_downloads');

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Accessibility WebView Demo',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        splashFactory: NoSplash.splashFactory,
        useMaterial3: false,
      ),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Home Page'),
      ),
      body: Center(
        child: ElevatedButton(
          child: const Text('Open WebView Page'),
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const WebViewPage(),
              ),
            );
          },
        ),
      ),
    );
  }
}

class WebViewPage extends StatefulWidget {
  const WebViewPage({super.key});

  @override
  State<WebViewPage> createState() => _WebViewPageState();
}

class _WebViewPageState extends State<WebViewPage> {
  late final WebViewController controller;

  bool isLoading = true;

  @override
  void initState() {
    super.initState();

    controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel(
        'initiatePayment',
        onMessageReceived: _handleInitiatePayment,
      )
      ..addJavaScriptChannel(
        'unload',
        onMessageReceived: _handleUnload,
      )
      ..addJavaScriptChannel(
        'downloadReceipt',
        onMessageReceived: _handleDownloadReceipt,
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (String url) {
            debugPrint('onPageStarted: $url');
            if (!mounted) {
              return;
            }
            setState(() {
              isLoading = true;
            });
          },
          onPageFinished: (String url) async {
            debugPrint('onPageFinished: $url');

            try {
              final Object bridgeCheck =
                  await controller.runJavaScriptReturningResult('''
                JSON.stringify({
                  hasInitiatePayment: !!window.initiatePayment,
                  hasInitiatePaymentPostMessage: !!window.initiatePayment?.postMessage,
                  hasDownloadReceipt: !!window.downloadReceipt,
                  hasDownloadReceiptPostMessage: !!window.downloadReceipt?.postMessage,
                  hasUnload: !!window.unload,
                  hasUnloadPostMessage: !!window.unload?.postMessage
                })
              ''');
              debugPrint('Bridge check: $bridgeCheck');
            } catch (error) {
              debugPrint('Bridge check failed: $error');
            }

            if (!mounted) {
              return;
            }
            setState(() {
              isLoading = false;
            });
          },
          onNavigationRequest: (NavigationRequest request) {
            debugPrint(
              'onNavigationRequest: url=${request.url}, isMainFrame=${request.isMainFrame}',
            );
            return NavigationDecision.navigate;
          },
          onWebResourceError: (WebResourceError error) {
            debugPrint(
              'onWebResourceError: '
              'code=${error.errorCode}, '
              'description=${error.description}, '
              'errorType=${error.errorType}, '
              'isForMainFrame=${error.isForMainFrame}, '
              'url=${error.url}',
            );
          },
        ),
      )
      ..loadRequest(Uri.parse(_setuSandboxUrl));
  }

  void _handleInitiatePayment(JavaScriptMessage message) {
    debugPrint('initiatePayment received: ${message.message}');

    final dynamic decoded = _tryDecodeJson(
      message.message,
      channelName: 'initiatePayment',
    );
    if (decoded != null) {
      debugPrint('payment data decoded:\n${_prettyPrintJson(decoded)}');
    }

    _showSnackBar('Payment callback received');
  }

  void _handleUnload(JavaScriptMessage message) {
    debugPrint('unload received: ${message.message}');

    final dynamic decoded = _tryDecodeJson(
      message.message,
      channelName: 'unload',
    );
    if (decoded != null) {
      debugPrint('unload data decoded:\n${_prettyPrintJson(decoded)}');
    }

    _showSnackBar('Unload callback received');
  }

  Future<void> _handleDownloadReceipt(JavaScriptMessage message) async {
    debugPrint('downloadReceipt received: ${message.message}');

    final dynamic decoded = _tryDecodeJson(
      message.message,
      channelName: 'downloadReceipt',
    );
    if (decoded != null) {
      debugPrint('downloadReceipt data decoded:\n${_prettyPrintJson(decoded)}');
    }

    final String? url = decoded is Map
        ? decoded['url']?.toString()
        : null;

    if (url == null || url.isEmpty) {
      debugPrint('downloadReceipt rejected: missing url');
      _showSnackBar('Invalid receipt URL');
      return;
    }

    try {
      final Object? result = await _downloadChannel.invokeMethod(
        'enqueueDownload',
        <String, dynamic>{
          'url': url,
          'fileName': 'receipt.pdf',
          'mimeType': 'application/pdf',
        },
      );
      debugPrint('downloadReceipt enqueue result: $result');
      _showSnackBar('Receipt download started');
    } on MissingPluginException catch (error) {
      debugPrint('downloadReceipt bridge missing: $error');
      _showSnackBar('Receipt download bridge unavailable');
    } on PlatformException catch (error) {
      debugPrint(
        'downloadReceipt failed: code=${error.code}, message=${error.message}',
      );
      _showSnackBar('Could not start receipt download');
    }
  }

  dynamic _tryDecodeJson(String rawMessage, {required String channelName}) {
    try {
      return jsonDecode(rawMessage);
    } catch (error) {
      debugPrint('$channelName JSON decode failed: $error');
      return null;
    }
  }

  String _prettyPrintJson(dynamic payload) {
    const JsonEncoder encoder = JsonEncoder.withIndent('  ');
    return encoder.convert(payload);
  }

  void _showSnackBar(String message) {
    if (!mounted) {
      return;
    }

    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('WebView Screen'),
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: const Padding(
                padding: EdgeInsets.all(16.0),
                child: Text(
                  'Setu Sandbox Demo',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            Stack(
              children: [
                SizedBox(
                  height: 700,
                  child: WebViewWidget(
                    controller: controller,
                  ),
                ),
                if (isLoading)
                  Positioned.fill(
                    child: BlockSemantics(
                      blocking: true,
                      child: GestureDetector(
                        onTap: () {},
                        child: Container(
                          color: Colors.transparent,
                          alignment: Alignment.center,
                          child: Container(
                            padding: const EdgeInsets.all(20),
                            color: Colors.white,
                            child: const Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                CircularProgressIndicator(),
                                SizedBox(height: 16),
                                Text(
                                  'Loading web content...',
                                  style: TextStyle(fontSize: 18),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
