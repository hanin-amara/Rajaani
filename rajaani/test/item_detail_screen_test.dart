import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rajaani/screens/item_detail_screen.dart';
import 'package:rajaani/services/items_service.dart';

Item _item({bool isResolved = false, double? similarity, ItemOwner? owner}) {
  return Item(
    id: 1,
    status: 'perdu',
    statusDisplay: 'Perdu',
    title: 'Sac à dos',
    description: 'Sac violet oublié près du parc.',
    category: 'Sacs',
    color: 'Violet',
    location: 'Centre-ville',
    date: DateTime(2026, 12, 20),
    createdAt: DateTime(2026, 12, 21),
    isResolved: isResolved,
    similarity: similarity,
    owner: owner,
    photos: const [],
  );
}

void main() {
  testWidgets('shows item details without placeholder features', (
    tester,
  ) async {
    await tester.pumpWidget(MaterialApp(home: ItemDetailScreen(item: _item())));

    expect(find.text('Sac à dos'), findsOneWidget);
    expect(find.text('Centre-ville'), findsOneWidget);
    expect(find.text('Violet'), findsOneWidget);
    expect(find.text('87 %'), findsNothing);
    expect(find.text('Voir les correspondances'), findsNothing);
    expect(find.byIcon(Icons.favorite_border), findsNothing);
    expect(find.text('Annonceur Rajja3ni'), findsNothing);
  });

  testWidgets('shows the real photo score and resolved status', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ItemDetailScreen(
          item: _item(
            isResolved: true,
            similarity: 0.81,
            owner: ItemOwner(id: 2, fullName: 'Amine'),
          ),
        ),
      ),
    );

    expect(find.text('81 %'), findsOneWidget);
    expect(find.text('Restitué'), findsOneWidget);
    expect(find.text('Objet restitué'), findsOneWidget);

    final button = tester.widget<ElevatedButton>(
      find.widgetWithText(ElevatedButton, 'Objet restitué'),
    );
    expect(button.onPressed, isNull);
  });
}
