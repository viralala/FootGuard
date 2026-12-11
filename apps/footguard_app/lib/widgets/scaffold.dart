import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api/api_client.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'chips.dart';
import 'controls.dart';

/// Standard patient screen: serif title, EN/हिं toggle, read-aloud, centred phone-width content.
class FgScaffold extends StatelessWidget {
  const FgScaffold({
    super.key,
    required this.title,
    required this.summary,
    required this.body,
    this.actions = const [],
    this.bottomPad = 110,
    this.showBack,
    this.bottom,
  });

  final String title;
  final String Function() summary;
  final Widget body;
  final List<Widget> actions;
  final double bottomPad;
  final bool? showBack;
  final Widget? bottom;

  @override
  Widget build(BuildContext context) {
    final canPop = showBack ?? Navigator.of(context).canPop();
    final fg = context.fg;
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        toolbarHeight: 72,
        titleSpacing: canPop ? 0 : 22,
        leading: canPop
            ? IconButton(
                icon: const Icon(Icons.arrow_back_rounded),
                tooltip: context.read<AppState>().t('common.back'),
                onPressed: () => Navigator.of(context).maybePop(),
              )
            : null,
        title: Text(title.toUpperCase(),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: T.display(title.length > 16 ? 22 : 28, color: fg.text, height: 1.0)),
        actions: [
          ...actions,
          const LangPicker(compact: true),
          const SizedBox(width: 6),
          const ThemeToggle(),
          const SizedBox(width: 6),
          SpeakButton(summary: summary),
          const SizedBox(width: 14),
        ],
        bottom: PreferredSize(preferredSize: const Size.fromHeight(1), child: Container(height: 1, color: fg.line)),
      ),
      body: PhoneWidth(child: body),
      bottomNavigationBar: bottom,
      extendBody: true,
    );
  }

  static EdgeInsets pad(double bottom) => EdgeInsets.fromLTRB(20, 10, 20, bottom);
}

/// Keeps content phone-width on wide screens (web demo on a laptop).
class PhoneWidth extends StatelessWidget {
  const PhoneWidth({super.key, required this.child, this.max = 560});

  final Widget child;
  final double max;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(constraints: BoxConstraints(maxWidth: max), child: child),
      );
}

/// Loads data and shows loading / friendly error with retry. Call `reload()` via the GlobalKey or pull to refresh.
class AsyncView<D> extends StatefulWidget {
  const AsyncView({super.key, required this.load, required this.builder, this.onData});

  final Future<D> Function() load;
  final Widget Function(BuildContext context, D data, Future<void> Function() reload) builder;
  final void Function(D data)? onData;

  @override
  State<AsyncView<D>> createState() => AsyncViewState<D>();
}

class AsyncViewState<D> extends State<AsyncView<D>> {
  D? _data;
  Object? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    reload();
  }

  Future<void> reload() async {
    setState(() {
      _loading = _data == null;
      _error = null;
    });
    try {
      final d = await widget.load();
      if (!mounted) return;
      widget.onData?.call(d);
      setState(() {
        _data = d;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const LoadingView();
    if (_error != null && _data == null) return ErrorView(error: _error!, onRetry: reload);
    return widget.builder(context, _data as D, reload);
  }
}

class LoadingView extends StatelessWidget {
  const LoadingView({super.key, this.message});
  final String? message;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const SizedBox.square(dimension: 34, child: CircularProgressIndicator(strokeWidth: 3)),
        const SizedBox(height: 16),
        MonoLabel(message ?? app.t('common.loading'), size: 12),
      ]),
    );
  }
}

class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final fg = context.fg;
    final offline = error is ApiException && (error as ApiException).offline;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(offline ? Icons.cloud_off_rounded : Icons.error_outline_rounded, size: 48, color: fg.warn),
          const SizedBox(height: 16),
          Text(offline ? app.t('common.offline_title') : app.t('common.error_title'),
              style: T.serif(30, color: fg.text), textAlign: TextAlign.center),
          const SizedBox(height: 10),
          Text(offline ? app.t('common.offline_body') : error.toString(),
              style: T.body(18, color: fg.muted), textAlign: TextAlign.center),
          const SizedBox(height: 6),
          MonoLabel(app.apiBase, size: 11),
          const SizedBox(height: 22),
          BigButton(
              label: app.t('common.retry'),
              icon: Icons.refresh_rounded,
              tone: BigTone.primary,
              onPressed: onRetry,
              expand: false),
        ]),
      ),
    );
  }
}

/// Snackbar helper.
void toast(BuildContext context, String msg) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg)));
}

String errText(Object e) => e is ApiException ? e.message : e.toString();
