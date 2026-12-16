// media3_live_preview.dart - BUILD 257 ANDROID
// TVAllstream - Integrated LIVE TV preview.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';
import '../l10n/app_localizations.dart';

class Media3LivePreview extends StatelessWidget {
  final VideoPlayerController? controller;
  final String channelName;
  final bool loading;
  final bool failed;
  final bool recovering;
  final bool buffering;
  final bool fullscreen;

  final VoidCallback? onFullscreen;
  final VoidCallback? onRetry;

  const Media3LivePreview({
    super.key,
    required this.controller,
    required this.channelName,
    this.loading = false,
    this.failed = false,
    this.recovering = false,
    this.buffering = false,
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
              recovering: recovering,
              buffering: buffering,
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
  final VideoPlayerController? controller;
  final String channelName;

  final bool loading;
  final bool failed;
  final bool recovering;
  final bool buffering;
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
    required this.recovering,
    required this.buffering,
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
              if (controller != null &&
                  controller.value.isInitialized &&
                  !widget.failed)
                Center(
                  child: AspectRatio(
                    aspectRatio: controller.value.aspectRatio,
                    child: VideoPlayer(
                      controller,
                      key: ObjectKey(controller),
                    ),
                  ),
                ),

              if (controller == null &&
                  !widget.recovering &&
                  !widget.buffering &&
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

              if ((widget.recovering || widget.buffering) &&
                  !widget.failed)
                Positioned(
                  right: 18,
                  bottom: widget.fullscreen ? 18 : 44,
                  child: const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      color: gold,
                      strokeWidth: 1.5,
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
                            color: gold,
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
