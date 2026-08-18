import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/theme/app_colors.dart';
import 'cast_cubit.dart';
import 'cast_models.dart';

/// Bouton Cast (icone MediaRouter). Masque tant qu'aucun recepteur n'est visible.
/// Occupe toujours 48 px de large pour garder l'entete symetrique.
class CastButton extends StatelessWidget {
  const CastButton({super.key, this.size = 24});

  final double size;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CastCubit, CastState>(
      buildWhen: (CastState a, CastState b) =>
          a.connection != b.connection || a.supported != b.supported,
      builder: (BuildContext context, CastState state) {
        if (!state.supported && !state.isAvailable) return const SizedBox(width: 48);
        final bool connected = state.isConnected;
        return IconButton(
          tooltip: connected ? 'Diffusion en cours' : 'Diffuser',
          iconSize: size,
          onPressed: () => showCastPicker(context),
          icon: Icon(
            connected ? Icons.cast_connected_rounded : Icons.cast_rounded,
            color: connected ? AppColors.primaryOf(context) : AppColors.textMuted,
          ),
        );
      },
    );
  }
}

/// Ouvre le selecteur d'appareils Cast (et lance la decouverte active).
Future<void> showCastPicker(BuildContext context) {
  final CastCubit cubit = context.read<CastCubit>();
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (BuildContext _) =>
        BlocProvider<CastCubit>.value(value: cubit, child: const _CastPickerSheet()),
  );
}

class _CastPickerSheet extends StatefulWidget {
  const _CastPickerSheet();

  @override
  State<_CastPickerSheet> createState() => _CastPickerSheetState();
}

class _CastPickerSheetState extends State<_CastPickerSheet> {
  @override
  void initState() {
    super.initState();
    context.read<CastCubit>().startDiscovery();
  }

  @override
  void dispose() {
    context.read<CastCubit>().stopDiscovery();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: BlocBuilder<CastCubit, CastState>(
        builder: (BuildContext context, CastState state) {
          final CastCubit cubit = context.read<CastCubit>();
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  const SizedBox(width: 20),
                  Icon(Icons.cast_rounded, size: 20, color: AppColors.primaryOf(context)),
                  const SizedBox(width: 10),
                  const Text('Diffuser vers un appareil',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                ],
              ),
              const SizedBox(height: 8),
              if (state.isConnected)
                ListTile(
                  leading: Icon(Icons.cast_connected_rounded, color: AppColors.primaryOf(context)),
                  title: Text(state.deviceName ?? 'Chromecast'),
                  subtitle: const Text('Connecte'),
                  trailing: TextButton(
                    onPressed: () {
                      cubit.disconnect();
                      Navigator.of(context).pop();
                    },
                    child: const Text('Deconnecter'),
                  ),
                )
              else if (state.devices.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 28),
                  child: Column(
                    children: <Widget>[
                      SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.4),
                      ),
                      SizedBox(height: 14),
                      Text('Recherche d\u0027appareils Cast...',
                          style: TextStyle(color: AppColors.textMuted, fontSize: 13)),
                      SizedBox(height: 6),
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: 30),
                        child: Text(
                          'Telephone et enceinte (Google Home, Nest, Chromecast) '
                          'doivent etre sur le meme reseau Wi-Fi.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: AppColors.textFaint, fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                )
              else
                ...state.devices.map((CastDevice device) => ListTile(
                      leading: const Icon(Icons.cast_rounded),
                      title: Text(device.name),
                      subtitle: device.description.isEmpty ? null : Text(device.description),
                      onTap: () {
                        cubit.selectDevice(device.id);
                        Navigator.of(context).pop();
                      },
                    )),
              const SizedBox(height: 12),
            ],
          );
        },
      ),
    );
  }
}