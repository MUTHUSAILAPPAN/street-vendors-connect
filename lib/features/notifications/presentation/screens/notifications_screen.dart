import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/widgets/app_logo.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = FirebaseAuth.instance.currentUser;

    return Scaffold(
      appBar: AppBar(
        leading: const AppLogoLeading(),
        title: const Text('Notifications'),
      ),
      body: user == null
          ? const Center(child: Text('Sign in to view notifications.'))
          : StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance
                  .collection('notifications')
                  .where('userId', isEqualTo: user.uid)
                  .orderBy('createdAt', descending: true)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(child: Text('Unable to load notifications: ${snapshot.error}'));
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }

                final docs = snapshot.data!.docs;
                if (docs.isEmpty) {
                  return const Center(child: Text('No route notifications yet.'));
                }

                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: docs.length,
                  separatorBuilder: (context, index) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final data = docs[index].data();
                    final title = (data['title'] as String?) ?? 'Route update';
                    final body = (data['body'] as String?) ?? '';
                    final streetName = (data['streetName'] as String?) ?? '';
                    final routeSetName = (data['routeSetName'] as String?) ?? '';
                    final eventType = (data['eventType'] as String?) ?? 'arrived';

                    return Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: eventType == 'arrived'
                            ? const Color(0xFF123624)
                            : const Color(0xFF171C25),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                          const SizedBox(height: 4),
                          Text(body, style: const TextStyle(color: Colors.white70)),
                          if (streetName.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text('Street: $streetName', style: const TextStyle(color: Colors.white54, fontSize: 12)),
                          ],
                          if (routeSetName.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text('Route set: $routeSetName', style: const TextStyle(color: Colors.white54, fontSize: 12)),
                          ],
                        ],
                      ),
                    );
                  },
                );
              },
            ),
    );
  }
}
