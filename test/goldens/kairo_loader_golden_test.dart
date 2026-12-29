import 'package:flutter/material.dart';
import 'package:kairotasks/core/extensions/context_extensions.dart';
import 'package:kairotasks/core/widgets/kairo_loader.dart';

import '../helpers/golden.dart';

void main() {
  // Reduced motion gives the loader's still frame, so the golden is stable.
  goldenTest(
    'kairo_loader',
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: true),
      child: GoldenCanvas(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            const KairoLoader(),
            const KairoLoader.inline(),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: context.appColors.ink,
                borderRadius: BorderRadius.circular(22),
              ),
              child: KairoLoader.inline(color: context.appColors.lime),
            ),
          ],
        ),
      ),
    ),
  );
}
