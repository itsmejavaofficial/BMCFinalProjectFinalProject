import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final User? _user = FirebaseAuth.instance.currentUser;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  String _filter = 'all'; // 'all', 'unread', 'read'

  @override
  void initState() {
    super.initState();
  }

  Future<void> _markNotificationAsRead(String docId) async {
    if (_user == null) return;

    final doc = await _firestore.collection('notifications').doc(docId).get();
    if (doc.exists && (doc.data()?['isRead'] == false)) {
      try {
        await _firestore.collection('notifications').doc(docId).update({
          'isRead': true,
        });
        print('Notification $docId marked as read.');
      } catch (e) {
        print('Error marking notification as read: $e');
      }
    }
  }

  Future<void> _markAllAsRead() async {
    if (_user == null) return;

    try {
      // Get all unread notifications for this user
      final querySnapshot = await _firestore
          .collection('notifications')
          .where('userId', isEqualTo: _user!.uid)
          .where('isRead', isEqualTo: false)
          .get();

      if (querySnapshot.docs.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No unread notifications to mark as read.'),
            backgroundColor: Colors.blue,
          ),
        );
        return;
      }

      // Batch update all unread notifications
      final batch = _firestore.batch();
      for (final doc in querySnapshot.docs) {
        batch.update(doc.reference, {'isRead': true});
      }

      await batch.commit();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Marked ${querySnapshot.docs.length} notifications as read.'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error marking all as read: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Widget _buildFilterChip(String filter, String label, int count) {
    return FilterChip(
      selected: _filter == filter,
      onSelected: (selected) {
        setState(() {
          _filter = filter;
        });
      },
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label),
          if (count > 0) ...[
            const SizedBox(width: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: _filter == filter ? Colors.white : Colors.grey[300],
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                count.toString(),
                style: TextStyle(
                  fontSize: 12,
                  color: _filter == filter ? Colors.blue : Colors.grey[700],
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ],
      ),
      selectedColor: Colors.blue,
      checkmarkColor: Colors.white,
      labelStyle: TextStyle(
        color: _filter == filter ? Colors.white : Colors.black,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _user == null
          ? const Center(child: Text('Please log in.'))
          : StreamBuilder<QuerySnapshot>(
        stream: _firestore
            .collection('notifications')
            .where('userId', isEqualTo: _user!.uid)
            .orderBy('createdAt', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return Scaffold(
              appBar: AppBar(title: const Text('Notifications')),
              body: const Center(child: Text('You have no notifications.')),
            );
          }

          final allDocs = snapshot.data!.docs;

          // Calculate counts
          final unreadDocs = allDocs.where((doc) =>
          (doc.data() as Map<String, dynamic>)['isRead'] == false).toList();
          final readDocs = allDocs.where((doc) =>
          (doc.data() as Map<String, dynamic>)['isRead'] == true).toList();

          // Filter documents based on current filter
          List<QueryDocumentSnapshot> filteredDocs = [];
          switch (_filter) {
            case 'unread':
              filteredDocs = unreadDocs;
              break;
            case 'read':
              filteredDocs = readDocs;
              break;
            default:
              filteredDocs = allDocs;
          }

          return Scaffold(
            appBar: AppBar(
              title: const Text('Notifications'),
              actions: [
                if (unreadDocs.isNotEmpty)
                  IconButton(
                    icon: const Icon(Icons.mark_email_read),
                    onPressed: _markAllAsRead,
                    tooltip: 'Mark all as read',
                  ),
              ],
            ),
            body: Column(
              children: [
                // Filter Chips
                Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _buildFilterChip('all', 'All', allDocs.length),
                      _buildFilterChip('unread', 'Unread', unreadDocs.length),
                      _buildFilterChip('read', 'Read', readDocs.length),
                    ],
                  ),
                ),

                // Notifications List
                Expanded(
                  child: filteredDocs.isEmpty
                      ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          _filter == 'unread' ? Icons.notifications_none : Icons.mark_email_read,
                          size: 64,
                          color: Colors.grey[400],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          _filter == 'unread'
                              ? 'No unread notifications'
                              : 'No read notifications',
                          style: TextStyle(
                            fontSize: 16,
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  )
                      : ListView.builder(
                    itemCount: filteredDocs.length,
                    itemBuilder: (context, index) {
                      final doc = filteredDocs[index];
                      final data = doc.data() as Map<String, dynamic>;
                      final timestamp = (data['createdAt'] as Timestamp?);
                      final formattedDate = timestamp != null
                          ? DateFormat('MM/dd/yy hh:mm a').format(timestamp.toDate())
                          : '';

                      final bool isRead = data['isRead'] == true;

                      return Dismissible(
                        key: Key(doc.id),
                        direction: DismissDirection.endToStart,
                        background: Container(
                          color: Colors.green,
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 20),
                          child: const Icon(
                            Icons.mark_email_read,
                            color: Colors.white,
                          ),
                        ),
                        onDismissed: (direction) {
                          if (!isRead) {
                            _markNotificationAsRead(doc.id);
                          }
                        },
                        child: Card(
                          margin: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 4,
                          ),
                          color: isRead ? Colors.white : Colors.blue[50],
                          child: ListTile(
                            onTap: () {
                              if (!isRead) {
                                _markNotificationAsRead(doc.id);
                              }
                            },
                            leading: isRead
                                ? const Icon(Icons.mark_email_read, color: Colors.grey)
                                : Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.deepPurple,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Text(
                                'NEW',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            title: Text(
                              data['title'] ?? 'No Title',
                              style: TextStyle(
                                fontWeight: !isRead ? FontWeight.bold : FontWeight.normal,
                                color: !isRead ? Colors.deepPurple : Colors.black,
                              ),
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(data['body'] ?? ''),
                                const SizedBox(height: 4),
                                Text(
                                  formattedDate,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey[600],
                                  ),
                                ),
                              ],
                            ),
                            isThreeLine: true,
                            trailing: !isRead
                                ? IconButton(
                              icon: const Icon(Icons.mark_email_read),
                              onPressed: () => _markNotificationAsRead(doc.id),
                              tooltip: 'Mark as read',
                            )
                                : null,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}