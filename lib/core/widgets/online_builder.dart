import 'package:flutter/widgets.dart';

import '../network/reachability.dart';

/// Rebuilds with whether the server is reachable ([Reachability]), so
/// actions that need the network can pause while offline.
class OnlineBuilder extends StatelessWidget {
  const OnlineBuilder({required this.builder, super.key});

  // The flag is the whole point of the builder.
  // ignore: avoid_positional_boolean_parameters
  final Widget Function(BuildContext context, bool online) builder;

  @override
  Widget build(BuildContext context) => StreamBuilder<bool>(
    stream: Reachability.instance.changes,
    initialData: Reachability.instance.online,
    builder: (context, snapshot) =>
        builder(context, snapshot.data ?? Reachability.instance.online),
  );
}
