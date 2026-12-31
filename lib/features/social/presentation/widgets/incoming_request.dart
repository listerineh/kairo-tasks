import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/widgets/online_builder.dart';
import '../../domain/entities/person.dart';
import '../bloc/social_bloc.dart';
import 'request_card.dart';

/// A friend request that can be answered, on the Muro and in Amigos.
class IncomingRequest extends StatelessWidget {
  const IncomingRequest({required this.request, super.key});

  final FriendRequest request;

  @override
  Widget build(BuildContext context) {
    final bloc = context.read<SocialBloc>();
    return OnlineBuilder(
      builder: (context, online) => RequestCard(
        request: request,
        onAccept: online
            ? () {
                unawaited(HapticFeedback.lightImpact());
                bloc.add(FriendRequestAnswered(request, accept: true));
              }
            : null,
        onDecline: online
            ? () => bloc.add(FriendRequestAnswered(request, accept: false))
            : null,
      ),
    );
  }
}
