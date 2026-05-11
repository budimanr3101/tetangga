import 'package:flutter/material.dart';

import 'package:tetangga_app/shell/theme/app_theme.dart';

/// Detail page for a laporan darurat with timeline view.
class LaporanDetailPage extends StatelessWidget {
  final Map<String, dynamic> report;
  final bool isAdmin;
  final void Function(Map<String, dynamic> report)? onRespond;

  const LaporanDetailPage({
    super.key,
    required this.report,
    this.isAdmin = false,
    this.onRespond,
  });

  @override
  Widget build(BuildContext context) {
    final category = report['category'] as String;
    final description = report['description'] as String;
    final status = report['status'] as String;
    final createdAt = DateTime.parse(report['created_at'] as String);
    final profile = report['profiles'] as Map<String, dynamic>?;
    final reporterName = profile?['display_name'] as String? ?? 'Anonim';
    final location = report['location_text'] as String? ?? '';
    final images = List<String>.from(report['images'] ?? []);
    final responseNote = report['response_note'] as String?;
    final responseImages = List<String>.from(report['response_images'] ?? []);
    final resolvedAt = report['resolved_at'] != null ? DateTime.parse(report['resolved_at'] as String) : null;

    return Scaffold(
      appBar: AppBar(title: const Text('Detail Laporan')),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
            // Report header card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.error.withValues(alpha: 0.3)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(_categoryIcon(category), size: 22, color: AppColors.error),
                      const SizedBox(width: 8),
                      Text(category.toUpperCase(), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.error, letterSpacing: 0.5)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(description, style: const TextStyle(fontSize: 15, color: AppColors.textPrimary, height: 1.5)),
                  if (location.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Row(children: [
                      const Icon(Icons.location_on_outlined, size: 14, color: AppColors.textTertiary),
                      const SizedBox(width: 4),
                      Text(location, style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                    ]),
                  ],
                  if (images.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 100,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: images.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (_, i) => ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.network(images[i], width: 100, height: 100, fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Container(width: 100, height: 100, color: AppColors.surfaceVariant)),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Text('Dilaporkan oleh $reporterName', style: const TextStyle(fontSize: 12, color: AppColors.textTertiary)),
                ],
              ),
            ),
            const SizedBox(height: 24),
            // Timeline
            const Text('Timeline', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
            const SizedBox(height: 16),
            // Step 1: Dilaporkan (always present)
            _TimelineStep(
              isFirst: true,
              isLast: status == 'dilaporkan',
              isActive: true,
              color: AppColors.error,
              title: 'Dilaporkan',
              subtitle: _formatDateTime(createdAt),
              description: 'Laporan diterima dari $reporterName',
            ),
            // Step 2: Diproses
            if (status == 'diproses' || status == 'selesai')
              _TimelineStep(
                isFirst: false,
                isLast: status == 'diproses',
                isActive: true,
                color: AppColors.secondary,
                title: 'Sedang Diproses',
                subtitle: responseNote != null ? 'Ditanggapi' : '',
                description: responseNote ?? 'Sedang ditindaklanjuti',
                images: status == 'diproses' ? responseImages : [],
              )
            else
              _TimelineStep(
                isFirst: false,
                isLast: true,
                isActive: false,
                color: AppColors.textTertiary,
                title: 'Menunggu Tanggapan',
                subtitle: '',
                description: 'Belum ada tindakan',
              ),
            // Step 3: Selesai
            if (status == 'selesai')
              _TimelineStep(
                isFirst: false,
                isLast: true,
                isActive: true,
                color: AppColors.success,
                title: 'Selesai',
                subtitle: resolvedAt != null ? _formatDateTime(resolvedAt) : '',
                description: responseNote ?? 'Laporan telah diselesaikan',
                images: responseImages,
              )
            else if (status == 'diproses')
              _TimelineStep(
                isFirst: false,
                isLast: true,
                isActive: false,
                color: AppColors.textTertiary,
                title: 'Menunggu Penyelesaian',
                subtitle: '',
                description: 'Proses masih berjalan',
              ),
          ],
        ),
      ),
          ),
          // Response button (admin/security only, if not resolved)
          if (isAdmin && status != 'selesai')
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              child: SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton.icon(
                  onPressed: () {
                    onRespond?.call(report);
                  },
                  icon: Icon(status == 'dilaporkan' ? Icons.reply : Icons.check_circle_outline, size: 18),
                  label: Text(
                    status == 'dilaporkan' ? 'Tanggapi Laporan' : 'Selesaikan Laporan',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: status == 'dilaporkan' ? AppColors.primary : AppColors.success,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  IconData _categoryIcon(String category) {
    switch (category) {
      case 'kebakaran': return Icons.local_fire_department;
      case 'pencurian': return Icons.security;
      case 'banjir': return Icons.water;
      case 'kecelakaan': return Icons.car_crash;
      case 'mencurigakan': return Icons.visibility;
      default: return Icons.report;
    }
  }

  String _formatDateTime(DateTime dt) {
    final months = ['', 'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];
    return '${dt.day} ${months[dt.month]} ${dt.year}, ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }
}

/// A single step in the vertical timeline.
class _TimelineStep extends StatelessWidget {
  final bool isFirst;
  final bool isLast;
  final bool isActive;
  final Color color;
  final String title;
  final String subtitle;
  final String description;
  final List<String> images;

  const _TimelineStep({
    required this.isFirst,
    required this.isLast,
    required this.isActive,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.description,
    this.images = const [],
  });

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Timeline line + dot
          SizedBox(
            width: 32,
            child: Column(
              children: [
                // Top line
                if (!isFirst)
                  Container(width: 2, height: 8, color: isActive ? color : AppColors.border),
                // Dot
                Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isActive ? color : AppColors.surfaceVariant,
                    border: Border.all(color: isActive ? color : AppColors.border, width: 2),
                  ),
                ),
                // Bottom line
                if (!isLast)
                  Expanded(child: Container(width: 2, color: AppColors.border)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          // Content
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(title, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: isActive ? color : AppColors.textTertiary)),
                      if (subtitle.isNotEmpty) ...[
                        const Spacer(),
                        Text(subtitle, style: const TextStyle(fontSize: 11, color: AppColors.textTertiary)),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(description, style: TextStyle(fontSize: 13, color: isActive ? AppColors.textSecondary : AppColors.textTertiary, height: 1.4)),
                  if (images.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 70,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: images.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 6),
                        itemBuilder: (_, i) => ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.network(images[i], width: 70, height: 70, fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Container(width: 70, height: 70, color: AppColors.surfaceVariant)),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
