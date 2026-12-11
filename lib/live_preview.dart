// live_preview.dart - BUILD 247 ANDROID
// TVAllstream - Integrated LIVE TV preview.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'l10n/app_localizations.dart';

class LivePreview extends StatelessWidget {
  final VideoController? controller;
  final String channelName;
  final bool loading;
  final bool failed;
  final bool fullscreen;

  final VoidCallback? onFullscreen;
  final VoidCallback? onRetry;

  const LivePreview({
    super.key,
    required this.controller,
    required this.channelName,
    this.loading = false,
    this.failed = false,
    this.fullscreen = false,
    this.onFullscreen,
    this.onRetry,
  });

  static const gold = Color(0xFFFFD700);
  static const background = Color(0xFF0A0A0A);

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final videoController = controller;

    final canExpand =
        videoController != null &&
        !loading &&
        !failed &&
        onFullscreen != null;

    final canRetry =
        failed && onRetry != null;

    final VoidCallback? action =
        canRetry ? onRetry :
        canExpand ? onFullscreen : null;

    return Shortcuts(
      shortcuts: const <ShortcutActivator, Intent>{
        SingleActivator(
          LogicalKeyboardKey.select,
        ): ActivateIntent(),

        SingleActivator(
          LogicalKeyboardKey.enter,
        ): ActivateIntent(),

        SingleActivator(
          LogicalKeyboardKey.numpadEnter,
        ): ActivateIntent(),

        SingleActivator(
          LogicalKeyboardKey.gameButtonA,
        ): ActivateIntent(),
      },

      child: FocusableActionDetector(
        enabled: action != null,

        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              action?.call();
              return null;
            },
          ),
        },

        child: Builder(
          builder: (context) {
            return _PreviewSurface(
              controller: videoController,
              channelName: channelName,
              loading: loading,
              failed: failed,
              fullscreen: fullscreen,
              loadingLabel: l.loading,
              errorLabel: l.error,
              retryLabel: l.retry,
              fullscreenLabel: l.fullscreen,
              onPressed: action,
            );
          },
        ),
      ),
    );
  }
}

class _PreviewSurface extends StatefulWidget {
  final VideoController? controller;
  final String channelName;

  final bool loading;
  final bool failed;
  final bool fullscreen;

  final String loadingLabel;
  final String errorLabel;
  final String retryLabel;
  final String fullscreenLabel;

  final VoidCallback? onPressed;

  const _PreviewSurface({
    required this.controller,
    required this.channelName,
    required this.loading,
    required this.failed,
    required this.fullscreen,
    required this.loadingLabel,
    required this.errorLabel,
    required this.retryLabel,
    required this.fullscreenLabel,
    required this.onPressed,
  });

  @override
  State<_PreviewSurface> createState() =>
      _PreviewSurfaceState();
}

class _PreviewSurfaceState
    extends State<_PreviewSurface> {

  static const gold = Color(0xFFFFD700);

  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;

    return Focus(
      canRequestFocus: false,

      onFocusChange: (focused) {
        if (mounted) {
          setState(() => _focused = focused);
        }
      },

      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onPressed,

        child: Container(
          clipBehavior: Clip.antiAlias,

          decoration: BoxDecoration(
            color: Colors.black,

            borderRadius: BorderRadius.circular(
              widget.fullscreen ? 0 : 8,
            ),

            border: widget.fullscreen
                ? null
                : Border.all(
                    color: _focused
                        ? gold
                        : const Color(0xFF665522),

                    width: _focused ? 3 : 1,
                  ),
          ),

          child: Stack(
            fit: StackFit.expand,

            children: [
              // The controller belongs to the parent.
              // No second Player is created here.
              if (controller != null && !widget.failed)
                Video(
                  controller: controller,
                  controls: NoVideoControls,
                  fit: BoxFit.contain,
                ),

              if (controller == null &&
                  !widget.loading &&
                  !widget.failed)
                const Center(
                  child: Icon(
                    Icons.live_tv,
                    color: gold,
                    size: 48,
                  ),
                ),

              // BUILD 247:
              // Show loading only in the small preview.
              // No loading spinner in fullscreen LIVE TV.
              if (widget.loading && !widget.fullscreen)
                ColoredBox(
                  color: Colors.black87,

                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,

                      children: [
                        const SizedBox(
                          width: 28,
                          height: 28,

                          child: CircularProgressIndicator(
                            color: gold,
                            strokeWidth: 2,
                          ),
                        ),

                        const SizedBox(height: 10),

                        Text(
                          widget.loadingLabel,

                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

              if (widget.failed)
                ColoredBox(
                  color: Colors.black,

                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(8),

                      child: Column(
                        mainAxisSize: MainAxisSize.min,

                        children: [
                          const Icon(
                            Icons.error_outline,
                            color: Colors.redAccent,
                            size: 30,
                          ),

                          const SizedBox(height: 6),

                          Text(
                            widget.errorLabel,
                            textAlign: TextAlign.center,

                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                            ),
                          ),

                          if (widget.onPressed != null) ...[
                            const SizedBox(height: 6),

                            Text(
                              widget.retryLabel.toUpperCase(),

                              style: const TextStyle(
                                color: gold,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),

              if (!widget.fullscreen &&
                  widget.channelName.isNotEmpty &&
                  !widget.loading &&
                  !widget.failed)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,

                  child: Container(
                    color: Colors.black54,

                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 7,
                    ),

                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            widget.channelName,

                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,

                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),

                        if (widget.onPressed != null)
                          Tooltip(
                            message: widget.fullscreenLabel,

                            child: const Icon(
                              Icons.fullscreen,
                              color: gold,
                              size: 24,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
