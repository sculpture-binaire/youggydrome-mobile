import 'package:flutter/material.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/state_views.dart';
import '../../../../shared/api/api_client.dart';
import '../../../../shared/models/subsonic_playlist.dart';

/// Feuille « Ajouter à une playlist » : liste les playlists et permet d'en créer.
class AddToPlaylistSheet extends StatefulWidget {
  const AddToPlaylistSheet({super.key, required this.songIds, required this.label});

  final List<String> songIds;
  final String label;

  /// Ouvre la feuille ; renvoie le nom de la playlist alimentée, ou `null`.
  static Future<String?> show(
    BuildContext context, {
    required List<String> songIds,
    required String label,
  }) {
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext sheetContext) =>
          AddToPlaylistSheet(songIds: songIds, label: label),
    );
  }

  @override
  State<AddToPlaylistSheet> createState() => _AddToPlaylistSheetState();
}

class _AddToPlaylistSheetState extends State<AddToPlaylistSheet> {
  final ApiClient _api = sl<ApiClient>();
  late Future<List<SubsonicPlaylist>> _playlists = _api.playlists();
  bool _busy = false;

  Future<void> _addTo(SubsonicPlaylist playlist) async {
    await _run(() => _api.updatePlaylist(playlist.id, songIdsToAdd: widget.songIds), playlist.name);
  }

  Future<void> _createAndAdd(String name) async {
    await _run(() => _api.createPlaylist(name, songIds: widget.songIds), name);
  }

  Future<void> _run(Future<void> Function() action, String name) async {
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) Navigator.of(context).pop(name);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  Future<void> _promptNewPlaylist() async {
    final String? name = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) => const _NewPlaylistDialog(),
    );
    if (name != null && name.isNotEmpty) await _createAndAdd(name);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      'Ajouter « ${widget.label} »',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                    ),
                  ),
                  if (_busy)
                    SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primaryOf(context)),
                    ),
                ],
              ),
            ),
            ListTile(
              leading: Icon(Icons.add_rounded, color: AppColors.primaryOf(context)),
              title: const Text('Nouvelle playlist'),
              onTap: _busy ? null : _promptNewPlaylist,
            ),
            const Divider(),
            Flexible(child: _buildList()),
          ],
        ),
      ),
    );
  }

  Widget _buildList() {
    return FutureBuilder<List<SubsonicPlaylist>>(
      future: _playlists,
      builder: (BuildContext context, AsyncSnapshot<List<SubsonicPlaylist>> snapshot) {
        if (snapshot.hasError) {
          return ErrorView(
            compact: true,
            message: snapshot.error.toString(),
            onRetry: () => setState(() => _playlists = _api.playlists()),
          );
        }
        if (!snapshot.hasData) return const LoadingView(height: 120);
        final List<SubsonicPlaylist> playlists = snapshot.data!;
        if (playlists.isEmpty) {
          return const Padding(
            padding: EdgeInsets.all(20),
            child: Text('Aucune playlist pour l’instant.',
                style: TextStyle(color: AppColors.textMuted)),
          );
        }
        return ListView.builder(
          shrinkWrap: true,
          itemCount: playlists.length,
          itemBuilder: (BuildContext context, int index) {
            final SubsonicPlaylist playlist = playlists[index];
            return ListTile(
              leading: const Icon(Icons.queue_music_rounded, color: AppColors.textMuted),
              title: Text(playlist.name, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text(pluralize(playlist.trackCount, 'titre')),
              onTap: _busy ? null : () => _addTo(playlist),
            );
          },
        );
      },
    );
  }
}

class _NewPlaylistDialog extends StatefulWidget {
  const _NewPlaylistDialog();

  @override
  State<_NewPlaylistDialog> createState() => _NewPlaylistDialogState();
}

class _NewPlaylistDialogState extends State<_NewPlaylistDialog> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Nouvelle playlist'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(hintText: 'Nom de la playlist'),
        onSubmitted: (String value) => Navigator.of(context).pop(value.trim()),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Annuler'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_controller.text.trim()),
          child: const Text('Créer'),
        ),
      ],
    );
  }
}
