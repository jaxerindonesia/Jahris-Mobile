class TaskItem {
  const TaskItem({
    required this.id,
    required this.title,
    required this.description,
    required this.assignee,
    required this.dueDate,
    required this.priority,
    required this.status,
    this.comments = const [],
    this.project,
    this.subtasks = const [],
    this.attachments = 0,
    this.startDate,
    this.memberNames = const [],
    this.categories = const [],
    this.files = const [],
  });

  final DateTime? startDate;
  final List<String> memberNames;
  final List<String> categories;
  final List<TaskAttachment> files;

  final String id;
  final String title;
  final String description;
  final String assignee;
  final DateTime dueDate;
  final String priority;
  final String status;
  final List<String> comments;
  final String? project;
  final List<TaskSubtask> subtasks;
  final int attachments;

  bool get isCompleted {
    final normalized = status.toLowerCase();
    return const [
      'selesai',
      'done',
      'completed',
      'complete',
    ].contains(normalized.trim());
  }

  int get completedSubtaskCount => subtasks.where((item) => item.done).length;

  bool matchesFilter(String filter) {
    if (filter == 'Semua') return true;
    if (filter == 'Selesai') return isCompleted;
    if (filter == 'Berjalan') return !isCompleted;
    return status.toLowerCase() == filter.toLowerCase();
  }

  // Terverifikasi dari board /task-managements/lists.
  factory TaskItem.fromJson(Map<String, dynamic> json) {
    final members = json['members'];
    final memberNames = members is List
        ? members
              .whereType<Map<String, dynamic>>()
              .map((item) {
                final user = item['user'];
                return user is Map<String, dynamic>
                    ? user['name']?.toString()
                    : item['name']?.toString();
              })
              .whereType<String>()
              .toList()
        : const <String>[];
    final assigneeNames = memberNames.join(', ');
    final rawCategories = json['categories'];
    final categoryNames = rawCategories is List
        ? rawCategories
              .whereType<Map<String, dynamic>>()
              .map((item) {
                final category = item['category'];
                return category is Map<String, dynamic>
                    ? category['name']?.toString()
                    : item['name']?.toString();
              })
              .whereType<String>()
              .toList()
        : const <String>[];
    final project = json['project'];
    final subtaskRaws = json['subtasks'] ?? json['checklist'];
    final attachmentRaws = json['attachments'];
    return TaskItem(
      id: json['id']?.toString() ?? '',
      title: json['title'] as String? ?? '-',
      description: json['description'] as String? ?? '-',
      assignee: assigneeNames.isNotEmpty
          ? assigneeNames
          : json['assignee'] as String? ?? '-',
      dueDate:
          DateTime.tryParse(json['dueDate'] as String? ?? '') ?? DateTime.now(),
      priority: json['priority'] as String? ?? 'Sedang',
      status: json['status'] as String? ?? 'Berjalan',
      comments: (json['comments'] as List<dynamic>? ?? const [])
          .whereType<String>()
          .toList(),
      project: project is Map<String, dynamic>
          ? (project['name'] ?? project['title'])?.toString()
          : project is String && project.isNotEmpty
          ? project
          : null,
      subtasks: subtaskRaws is List
          ? [
              for (final raw in subtaskRaws.whereType<Map<String, dynamic>>())
                TaskSubtask(
                  title: (raw['title'] ?? raw['name'])?.toString() ?? '-',
                  done: raw['done'] == true || raw['isDone'] == true,
                ),
            ]
          : const [],
      attachments: attachmentRaws is List
          ? attachmentRaws.length
          : attachmentRaws is num
          ? attachmentRaws.toInt()
          : 0,
      startDate: DateTime.tryParse(json['startDate'] as String? ?? ''),
      memberNames: memberNames,
      categories: categoryNames,
      files: attachmentRaws is List
          ? attachmentRaws
                .whereType<Map<String, dynamic>>()
                .map(TaskAttachment.fromJson)
                .where((item) => item.url.isNotEmpty)
                .toList()
          : const [],
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'description': description,
    'assignee': assignee,
    'dueDate': dueDate.toIso8601String(),
    'priority': priority,
    'status': status,
    'comments': comments,
    'project': project,
    'subtasks': [
      for (final subtask in subtasks)
        {'title': subtask.title, 'done': subtask.done},
    ],
    'attachments': attachments,
  };

  TaskItem copyWith({
    String? status,
    List<String>? comments,
    List<TaskSubtask>? subtasks,
  }) => TaskItem(
    id: id,
    title: title,
    description: description,
    assignee: assignee,
    dueDate: dueDate,
    priority: priority,
    status: status ?? this.status,
    comments: comments ?? this.comments,
    project: project,
    subtasks: subtasks ?? this.subtasks,
    attachments: attachments,
    startDate: startDate,
    memberNames: memberNames,
    categories: categories,
    files: files,
  );
}

/// Attachment tugas: file yang diunggah (punya objectKey) atau link.
class TaskAttachment {
  const TaskAttachment({
    required this.name,
    required this.url,
    this.objectKey,
    this.type,
    this.size,
  });

  final String name;
  final String url;
  final String? objectKey;
  final String? type;
  final int? size;

  bool get isImage {
    final value = '${type ?? ''} $url'.toLowerCase();
    return value.contains('image') ||
        RegExp(r'\.(png|jpe?g|gif|webp)(\?|$)').hasMatch(url.toLowerCase());
  }

  bool get isPdf =>
      (type ?? '').toLowerCase().contains('pdf') ||
      url.toLowerCase().contains('.pdf');

  /// Jenis attachment sesuai web: image, pdf, document, atau link.
  static String typeOf(String nameOrUrl) {
    final value = nameOrUrl.toLowerCase().split('?').first;
    if (RegExp(r'\.(png|jpe?g|gif|webp|bmp|heic)$').hasMatch(value)) {
      return 'image';
    }
    if (value.endsWith('.pdf')) return 'pdf';
    if (RegExp(r'\.(docx?|xlsx?|pptx?|csv|txt|zip)$').hasMatch(value)) {
      return 'document';
    }
    return 'link';
  }

  factory TaskAttachment.fromJson(Map<String, dynamic> json) => TaskAttachment(
    name: json['name']?.toString() ?? json['url']?.toString() ?? '-',
    url: json['url']?.toString() ?? '',
    objectKey: json['objectKey']?.toString(),
    type: json['type']?.toString(),
    size: (json['size'] as num?)?.toInt(),
  );

  Map<String, dynamic> toJson() => {
    'name': name.trim(),
    'url': url.trim(),
    'objectKey': objectKey,
    'type': type ?? typeOf(url),
  };
}

class TaskPerson {
  const TaskPerson({required this.id, required this.name});
  final String id;
  final String name;
}

class TaskListOption {
  const TaskListOption({required this.id, required this.name});
  final String id;
  final String name;
}

class TaskCategoryOption {
  const TaskCategoryOption({required this.id, required this.name});
  final String id;
  final String name;
}

class TaskSubtask {
  const TaskSubtask({required this.title, this.done = false});

  final String title;
  final bool done;
}

class TaskPage {
  const TaskPage({
    required this.items,
    required this.page,
    required this.total,
    required this.hasMore,
    this.allItems,
  });
  final List<TaskItem> items;
  final int page;
  final int total;
  final bool hasMore;
  final List<TaskItem>? allItems;
}

class TaskState {
  const TaskState({
    required this.items,
    required this.page,
    required this.total,
    required this.hasMore,
    this.filter = 'Semua',
    this.message,
    this.allItems,
    this.selectedDate,
  });
  final List<TaskItem> items;
  final int page;
  final int total;
  final bool hasMore;
  final String filter;
  final String? message;
  final List<TaskItem>? allItems;

  /// Tanggal yang dipilih di strip minggu. `null` berarti semua tanggal.
  final DateTime? selectedDate;

  bool get hasDateFilter => selectedDate != null;

  bool get isTodaySelected {
    final date = selectedDate;
    return date != null && DateUtilsX.isSameDay(date, DateTime.now());
  }

  /// Tugas pada daftar (sesuai filter status dan tanggal).
  List<TaskItem> get visibleItems {
    final date = selectedDate;
    if (date == null) return items;
    return items
        .where((item) => DateUtilsX.isSameDay(item.dueDate.toLocal(), date))
        .toList();
  }

  /// Ringkasan progres: tanggal terpilih, atau keseluruhan bila tanpa filter.
  List<TaskItem> get progressItems {
    final date = selectedDate;
    if (date == null) return overviewItems;
    return overviewItems
        .where((item) => DateUtilsX.isSameDay(item.dueDate.toLocal(), date))
        .toList();
  }

  int get progressCompleted =>
      progressItems.where((item) => item.isCompleted).length;
  int get progressTotal =>
      selectedDate == null ? overviewTotal : progressItems.length;

  List<TaskItem> get overviewItems => allItems ?? items;
  int get completedCount =>
      overviewItems.where((item) => item.isCompleted).length;
  int get pendingCount =>
      overviewItems.where((item) => !item.isCompleted).length;
  int get overviewTotal => allItems?.length ?? total;

  bool hasReminderOn(DateTime date) => overviewItems.any(
    (item) =>
        !item.isCompleted &&
        item.dueDate.year == date.year &&
        item.dueDate.month == date.month &&
        item.dueDate.day == date.day,
  );

  TaskState copyWith({
    List<TaskItem>? items,
    int? page,
    int? total,
    bool? hasMore,
    String? filter,
    String? message,
    bool clearMessage = false,
    List<TaskItem>? allItems,
    DateTime? selectedDate,
    bool clearSelectedDate = false,
  }) => TaskState(
    items: items ?? this.items,
    page: page ?? this.page,
    total: total ?? this.total,
    hasMore: hasMore ?? this.hasMore,
    filter: filter ?? this.filter,
    message: clearMessage ? null : message ?? this.message,
    allItems: allItems ?? this.allItems,
    selectedDate: clearSelectedDate ? null : selectedDate ?? this.selectedDate,
  );
}

abstract final class DateUtilsX {
  static bool isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

/// Departemen board tugas: anggota, list, dan list tujuan default.
class TaskDepartmentOption {
  const TaskDepartmentOption({
    required this.id,
    required this.name,
    required this.listId,
    required this.listName,
    this.lists = const [],
    this.members = const [],
  });

  final String id;
  final String name;

  /// List default tugas baru ("To Do", atau list pertama yang bukan Done).
  final String listId;
  final String listName;
  final List<TaskListOption> lists;
  final List<TaskPerson> members;
}

/// Payload POST /task-managements/tasks (terverifikasi dari web dev.jahris.id).
class NewTaskInput {
  const NewTaskInput({
    required this.title,
    required this.departmentId,
    required this.listId,
    required this.startDate,
    required this.dueDate,
    this.description,
    this.priority,
    this.memberIds = const [],
    this.categoryIds = const [],
    this.attachments = const [],
  });

  final String title;
  final String? description;

  /// Nilai API: URGENT, HIGH, MEDIUM, LOW.
  final String? priority;
  final String departmentId;
  final String listId;
  final DateTime startDate;
  final DateTime dueDate;
  final List<String> memberIds;
  final List<String> categoryIds;
  final List<TaskAttachment> attachments;

  static String _date(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';

  Map<String, dynamic> toJson() => {
    'title': title.trim(),
    'description': (description?.trim().isEmpty ?? true)
        ? null
        : description!.trim(),
    'priority': priority,
    'requester': null,
    'supportPic': null,
    'objective': null,
    'scope': null,
    'startDate': _date(startDate),
    'dueDate': _date(dueDate),
    'listId': listId,
    'departmentId': departmentId,
    'memberIds': memberIds,
    'categoryIds': categoryIds,
    'attachments': [
      for (final item in attachments)
        if (item.name.trim().isNotEmpty && item.url.trim().isNotEmpty)
          item.toJson(),
    ],
  };
}
