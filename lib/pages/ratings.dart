import 'package:barq_shared/barq_shared.dart';
import 'package:flutter/material.dart';

import '../common.dart';

/// What others said about one person. A hidden rating is kept but does not count.
class RatingTable extends StatelessWidget {
  const RatingTable({super.key, required this.api, required this.summary, required this.ratings, required this.reload});

  final Api api;
  final Map<String, dynamic> summary;
  final List<dynamic> ratings;
  final Future<void> Function() reload;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 24, bottom: 8),
          child: Text(
            '${tr(context, 'Ratings', 'التقييمات')}  ${stars(summary['average'])} (${count(summary['count'])})',
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
        DataList(
          columns: [
            tr(context, 'Date', 'التاريخ'),
            tr(context, 'From', 'من'),
            tr(context, 'Stars', 'النجوم'),
            tr(context, 'Comment', 'التعليق'),
            tr(context, 'Counted', 'محتسب'),
          ],
          rows: [
            for (final r in ratings)
              [
                dateTime(r['createdAt']),
                r['raterName'],
                '★ ${count(r['stars'])}',
                r['review'],
                Switch(
                  value: !(r['hidden'] == true || r['hidden'] == 1),
                  onChanged: (shown) async {
                    await run(context, () => api.post('/api/admin/ratings/${r['id']}/visibility', {'hidden': !shown}));
                    await reload();
                  },
                ),
              ],
          ],
        ),
      ],
    );
  }
}
