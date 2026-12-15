import 'package:barq_shared/barq_shared.dart';
import 'package:flutter/material.dart';

import '../common.dart';
import 'drivers.dart';
import 'ratings.dart';
import 'trips.dart';

class CustomersPage extends StatefulWidget {
  const CustomersPage({super.key, required this.api});

  final Api api;

  @override
  State<CustomersPage> createState() => _CustomersPageState();
}

class _CustomersPageState extends State<CustomersPage> {
  String _search = '';

  String get _path =>
      Uri(path: '/api/admin/customers', queryParameters: {if (_search.isNotEmpty) 'search': _search}).toString();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              labelText: tr(context, 'Name or phone', 'الاسم أو الهاتف'),
            ),
            onSubmitted: (v) => setState(() => _search = v.trim()),
          ),
        ),
        Expanded(
          child: Loader<List<dynamic>>(
            key: ValueKey(_path),
            load: () async => await widget.api.get(_path) as List<dynamic>,
            builder: (context, rows, reload) => SingleChildScrollView(
              child: DataList(
                columns: [
                  tr(context, 'Name', 'الاسم'),
                  tr(context, 'Phone', 'الهاتف'),
                  tr(context, 'Account', 'الحساب'),
                  tr(context, 'Completed', 'مكتملة'),
                  tr(context, 'Cancelled', 'ملغاة'),
                  tr(context, 'Joined', 'تاريخ التسجيل'),
                ],
                rows: [
                  for (final c in rows)
                    [
                      c['fullName'],
                      phoneText(c['phone']),
                      driverStatus(context, c['status']),
                      count(c['completedTrips']),
                      count(c['cancelledTrips']),
                      dateTime(c['createdAt']),
                    ],
                ],
                onTap: (i) async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => CustomerPage(api: widget.api, customer: rows[i]),
                    ),
                  );
                  await reload();
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class CustomerPage extends StatelessWidget {
  const CustomerPage({super.key, required this.api, required this.customer});

  final Api api;
  final Map<String, dynamic> customer;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('${customer['fullName']}')),
      body: Loader<Map<String, dynamic>>(
        load: () async => await api.get('/api/admin/customers/${customer['id']}') as Map<String, dynamic>,
        builder: (context, data, reload) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            phoneText(data['customer']['phone']),
            const SizedBox(height: 12),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: AccountButton(api: api, userId: customer['id'] as int, status: '${data['customer']['status']}'),
            ),
            const SizedBox(height: 16),
            TripTable(trips: data['trips'] as List, showCommission: false),
            RatingTable(
              api: api,
              summary: data['rating'] as Map<String, dynamic>,
              ratings: data['ratings'] as List,
              reload: reload,
            ),
          ],
        ),
      ),
    );
  }
}
