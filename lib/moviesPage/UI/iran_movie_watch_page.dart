import 'package:Mirarr/moviesPage/checkers/custom_tmdb_ids_effects.dart';
import 'package:Mirarr/moviesPage/functions/f2m_parser.dart';
import 'package:Mirarr/moviesPage/functions/watch_links.dart';
import 'package:Mirarr/utils/retro_pixel_theme.dart';
import 'package:Mirarr/widgets/expressive_interactive_container.dart';
import 'package:Mirarr/widgets/iran_watch_components.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher_string.dart';

class IranMovieWatchPage extends StatefulWidget {
  final int movieId;
  final String movieTitle;
  final String releaseDate;
  final String imdbId;
  final Future<List<F2MSeasonGroup>> Function(String imdbId)? f2mLoader;
  final Future<List<DownloadItem>> Function(
      String title, String year, String imdbIdWithoutTT)? directLoader;
  final Future<Map<String, Map<String, dynamic>>> Function()? watchOptionsLoader;

  const IranMovieWatchPage({
    super.key,
    required this.movieId,
    required this.movieTitle,
    required this.releaseDate,
    required this.imdbId,
    this.f2mLoader,
    this.directLoader,
    this.watchOptionsLoader,
  });

  @override
  State<IranMovieWatchPage> createState() => _IranMovieWatchPageState();
}

class _IranMovieWatchPageState extends State<IranMovieWatchPage> {
  // 1. F2M Downloads (Priority 1)
  List<F2MSeasonGroup> _f2mGroups = [];
  bool _isLoadingF2M = true;

  // 2. Direct Downloads (Priority 2)
  List<DownloadItem> _directDownloads = [];
  bool _isLoadingDirect = true;
  String _selectedServer = 'All';

  // 3. GitHub Watch Options (Priority 3)
  Map<String, Map<String, dynamic>> _watchOptions = {};
  bool _isLoadingWatchOptions = true;

  @override
  void initState() {
    super.initState();
    _loadAllSources();
  }

  Future<void> _loadAllSources() async {
    await Future.wait([
      _loadF2M(),
      _loadDirectDownloads(),
      _loadWatchOptions(),
    ]);
  }

  Future<void> _refreshAll() async {
    if (mounted) {
      setState(() {
        _isLoadingF2M = true;
        _isLoadingDirect = true;
        _isLoadingWatchOptions = true;
      });
    }
    await _loadAllSources();
  }

  Future<void> _loadF2M() async {
    try {
      final loader = widget.f2mLoader ?? fetchF2MDownloadLinks;
      final groups = await loader(widget.imdbId);
      if (mounted) {
        setState(() {
          _f2mGroups = groups;
          _isLoadingF2M = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _f2mGroups = [];
          _isLoadingF2M = false;
        });
      }
    }
  }

  Future<void> _loadDirectDownloads() async {
    try {
      final year = widget.releaseDate.split('-')[0];
      final imdbIdWithoutTT = widget.imdbId.startsWith('tt')
          ? widget.imdbId.substring(2)
          : widget.imdbId;

      final loader = widget.directLoader ?? fetchAllIranDownloadLinks;
      final downloads = await loader(
        widget.movieTitle,
        year,
        imdbIdWithoutTT,
      );

      if (mounted) {
        setState(() {
          _directDownloads = downloads;
          _selectedServer = 'All';
          _isLoadingDirect = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _directDownloads = [];
          _selectedServer = 'All';
          _isLoadingDirect = false;
        });
      }
    }
  }

  Future<void> _loadWatchOptions() async {
    try {
      final loader = widget.watchOptionsLoader ?? fetchSources;
      final rawSources = await loader();
      final optionUrls = rawSources.map((key, value) {
        final url = value['url']
            .toString()
            .replaceAll('{movieId}', widget.movieId.toString());
        return MapEntry(key, {...value, 'url': url});
      });

      if (mounted) {
        setState(() {
          _watchOptions = optionUrls;
          _isLoadingWatchOptions = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _watchOptions = {};
          _isLoadingWatchOptions = false;
        });
      }
    }
  }

  Future<void> _launchUrl(String url) async {
    try {
      if (await canLaunchUrlString(url)) {
        await launchUrlString(url);
      }
    } catch (_) {}
  }

  Future<void> _copyToClipboard(String url) async {
    await Clipboard.setData(ClipboardData(text: url));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Row(
            children: [
              Icon(Icons.check_circle_rounded, color: Colors.greenAccent, size: 20),
              SizedBox(width: 8),
              Text('URL copied to clipboard'),
            ],
          ),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final mainColor = getMovieColor(context, widget.movieId);
    final isDoneLoadingAll =
        !_isLoadingF2M && !_isLoadingDirect && !_isLoadingWatchOptions;

    final hasF2M = _f2mGroups.isNotEmpty;
    final hasDirect = _directDownloads.isNotEmpty;
    final hasWatch = _watchOptions.isNotEmpty;
    final hasAnyContent = hasF2M || hasDirect || hasWatch;

    final servers = <String>{
      for (final d in _directDownloads)
        if (d.server.isNotEmpty) d.server,
    }.toList();
    final filteredDirect = _selectedServer == 'All'
        ? _directDownloads
        : _directDownloads.where((d) => d.server == _selectedServer).toList();

    return Scaffold(
      backgroundColor: colorScheme.surface,
      appBar: AppBar(
        scrolledUnderElevation: 0,
        backgroundColor: colorScheme.surface,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.movieTitle,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Row(
              children: [
                if (widget.releaseDate.isNotEmpty) ...[
                  Text(
                    widget.releaseDate.split('-')[0],
                    style: TextStyle(
                      fontSize: 11,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                IranRegionBadge(accentColor: mainColor),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh Sources',
            onPressed: _refreshAll,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refreshAll,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: CustomScrollView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              slivers: [
                // Section 1: F2M Downloads (Priority 1)
                if (_isLoadingF2M)
                  SliverToBoxAdapter(
                    child: IranSectionHeader(
                      icon: Icons.cloud_download_rounded,
                      pixelAsset: RetroPixelAssets.download,
                      title: 'F2M Downloads',
                      accentColor: mainColor,
                      isLoading: true,
                    ),
                  )
                else if (hasF2M)
                  ..._buildF2MSlivers(theme, mainColor),

                // Section 2: Direct Downloads (Priority 2)
                if (_isLoadingDirect)
                  SliverToBoxAdapter(
                    child: IranSectionHeader(
                      icon: Icons.dns_rounded,
                      pixelAsset: RetroPixelAssets.folder,
                      title: 'Direct Server Downloads',
                      accentColor: mainColor,
                      isLoading: true,
                    ),
                  )
                else if (hasDirect)
                  ..._buildDirectDownloadsSlivers(
                    theme,
                    mainColor,
                    servers,
                    filteredDirect,
                  ),

                // Section 3: Watch Options (Priority 3)
                if (_isLoadingWatchOptions)
                  SliverToBoxAdapter(
                    child: IranSectionHeader(
                      icon: Icons.play_circle_filled_rounded,
                      pixelAsset: RetroPixelAssets.play,
                      title: 'Streaming Watch Options',
                      accentColor: mainColor,
                      isLoading: true,
                    ),
                  )
                else if (hasWatch)
                  ..._buildWatchOptionsSlivers(theme, mainColor),

                // All done and empty fallback
                if (isDoneLoadingAll && !hasAnyContent)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32.0),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                color: mainColor.withValues(alpha: 0.1),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.movie_outlined,
                                size: 40,
                                color: mainColor,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'No Options Available',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'No watch or download sources were found for this movie right now.',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 18),
                            FilledButton.tonalIcon(
                              onPressed: _refreshAll,
                              icon: const Icon(Icons.refresh_rounded, size: 18),
                              label: const Text('Try Again'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                const SliverToBoxAdapter(
                  child: SizedBox(height: 28),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // --- 1. F2M UI ---
  List<Widget> _buildF2MSlivers(ThemeData theme, Color mainColor) {
    final totalItems =
        _f2mGroups.fold<int>(0, (sum, group) => sum + group.items.length);
    final widgets = <Widget>[
      SliverToBoxAdapter(
        child: IranSectionHeader(
          icon: Icons.cloud_download_rounded,
          pixelAsset: RetroPixelAssets.download,
          title: 'F2M Downloads',
          accentColor: mainColor,
          count: totalItems,
        ),
      ),
    ];

    for (final group in _f2mGroups) {
      if (group.seasonName.isNotEmpty) {
        widgets.add(
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
              child: Text(
                group.seasonName,
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        );
      }

      widgets.add(
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final item = group.items[index];
                return IranF2MItemCard(
                  item: item,
                  accentColor: mainColor,
                  onLaunchUrl: _launchUrl,
                  onCopyUrl: _copyToClipboard,
                );
              },
              childCount: group.items.length,
            ),
          ),
        ),
      );
    }

    return widgets;
  }

  // --- 2. Direct Downloads UI ---
  List<Widget> _buildDirectDownloadsSlivers(
    ThemeData theme,
    Color mainColor,
    List<String> servers,
    List<DownloadItem> filteredDirect,
  ) {
    final radius = RetroPixelThemeExtension.radiusOr(context, 20);
    return [
      SliverToBoxAdapter(
        child: IranSectionHeader(
          icon: Icons.dns_rounded,
          pixelAsset: RetroPixelAssets.folder,
          title: 'Direct Server Downloads',
          accentColor: mainColor,
          count: filteredDirect.length,
        ),
      ),
      if (servers.length > 1)
        SliverToBoxAdapter(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Row(
              children: ['All', ...servers].map((server) {
                final selected = _selectedServer == server;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(server),
                    selected: selected,
                    selectedColor: mainColor.withValues(alpha: 0.2),
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected
                          ? mainColor
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(radius),
                    ),
                    side: BorderSide(
                      color: selected
                          ? mainColor.withValues(alpha: 0.5)
                          : theme.colorScheme.outlineVariant
                              .withValues(alpha: 0.35),
                    ),
                    onSelected: (_) {
                      setState(() {
                        _selectedServer = server;
                      });
                    },
                  ),
                );
              }).toList(),
            ),
          ),
        ),
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        sliver: SliverList(
          delegate: SliverChildBuilderDelegate(
            (context, index) {
              final item = filteredDirect[index];
              return IranDirectDownloadCard(
                fileName: item.fileName,
                server: item.server,
                size: item.size,
                qualitySource: item.fileName,
                mayCensorContent: item.mayCensorContent,
                accentColor: mainColor,
                onDownload: () => _launchUrl(item.url),
                onCopy: () => _copyToClipboard(item.url),
              );
            },
            childCount: filteredDirect.length,
          ),
        ),
      ),
    ];
  }

  // --- 3. Watch Options UI ---
  List<Widget> _buildWatchOptionsSlivers(ThemeData theme, Color mainColor) {
    final keys = _watchOptions.keys.toList();

    return [
      SliverToBoxAdapter(
        child: IranSectionHeader(
          icon: Icons.play_circle_filled_rounded,
          pixelAsset: RetroPixelAssets.play,
          title: 'Streaming Watch Options',
          accentColor: mainColor,
          count: keys.length,
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        sliver: SliverList(
          delegate: SliverChildBuilderDelegate(
            (context, index) {
              final key = keys[index];
              final optionData = _watchOptions[key];
              return _buildWatchOptionTile(theme, mainColor, key, optionData);
            },
            childCount: keys.length,
          ),
        ),
      ),
    ];
  }

  Widget _buildWatchOptionTile(ThemeData theme, Color mainColor, String name,
      Map<String, dynamic>? optionData) {
    final colorScheme = theme.colorScheme;
    final url = optionData?['url']?.toString() ?? '';
    final hasAds = optionData?['hasAds'] == true;
    final hasSubs = optionData?['hasSubs'] == true;
    final radius = RetroPixelThemeExtension.radiusOr(context, 16);

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: ExpressiveInteractiveContainer(
        borderRadius: radius,
        onTap: url.isNotEmpty ? () => _launchUrl(url) : null,
        child: Container(
          decoration: RetroPixelThemeExtension.adaptiveDecoration(
            context,
            fallbackRadius: 16,
            color: colorScheme.surfaceContainerLow,
            fallbackBorderColor: colorScheme.outlineVariant.withValues(alpha: 0.3),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: mainColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(
                    RetroPixelThemeExtension.radiusOr(context, 10),
                  ),
                ),
                child: Icon(Icons.play_arrow_rounded, color: mainColor, size: 18),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  name,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
              if (hasAds)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: IranMetaChip(
                    label: 'Ads',
                    backgroundColor: colorScheme.errorContainer,
                    textColor: colorScheme.onErrorContainer,
                  ),
                ),
              if (hasSubs)
                IranMetaChip(
                  label: 'Subs',
                  backgroundColor: mainColor.withValues(alpha: 0.16),
                  textColor: mainColor,
                ),
              const SizedBox(width: 8),
              Icon(
                Icons.open_in_new_rounded,
                size: 16,
                color: colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
