import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/browser_notifications.dart';
import '../core/constants.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../providers/app_state_provider.dart';
import '../widgets/common_widgets.dart';
import '../widgets/disclaimer_banner.dart';

class DocumentsScreen extends StatefulWidget {
  const DocumentsScreen({super.key});

  @override
  State<DocumentsScreen> createState() => _DocumentsScreenState();
}

class _DocumentsScreenState extends State<DocumentsScreen> {
  int? _selectedPrepId;
  int? _selectedReqId;
  bool _uploading = false;
  int? _busyDocId;

  Future<void> _pickAndUpload() async {
    final appState = context.read<AppStateProvider>();
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'png', 'jpg', 'jpeg', 'webp', 'bmp', 'tif', 'tiff'],
      withData: true,
    );
    if (result == null || result.files.isEmpty) return;
    final file = result.files.first;
    if (file.bytes == null) return;

    setState(() => _uploading = true);
    try {
      final doc = await appState.uploadDocument(
            bytes: file.bytes!,
            filename: file.name,
            preparationId: _selectedPrepId,
            requirementId: _selectedReqId,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Uploaded "${doc.originalFilename}" — OCR Preliminary Status: ${doc.latestOcr?.preliminaryStatus ?? 'Processed'}',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Upload failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _replaceDocument(DocumentModel doc) async {
    final appState = context.read<AppStateProvider>();
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'png', 'jpg', 'jpeg', 'webp', 'bmp', 'tif', 'tiff'],
      withData: true,
    );
    if (result == null || result.files.isEmpty) return;
    final file = result.files.first;
    if (file.bytes == null) return;

    setState(() => _busyDocId = doc.id);
    try {
      final updated = await appState.replaceDocument(
            documentId: doc.id,
            bytes: file.bytes!,
            filename: file.name,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                'Replaced with "${updated.originalFilename}" (v${updated.version}) • OCR: ${updated.latestOcr?.preliminaryStatus ?? 'Done'}'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Replace failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _busyDocId = null);
    }
  }

  Future<void> _downloadDocument(DocumentModel doc) async {
    try {
      final bytes = await context
          .read<AppStateProvider>()
          .api
          .downloadBytes('/documents/${doc.id}/download');
      BrowserUtils.downloadBytes(bytes, doc.originalFilename, doc.mimeType);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Download failed: $e')));
      }
    }
  }

  Future<void> _deleteDocument(DocumentModel doc) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Private Document?'),
        content: Text(
          'Permanently delete "${doc.originalFilename}" from your private CivicEase vault? '
          'Any linked checklist item will revert to pending.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: CivicTheme.statusDanger),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete Permanently'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    final appState = context.read<AppStateProvider>();
    setState(() => _busyDocId = doc.id);
    try {
      await appState.deleteDocument(doc.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Document deleted from private storage.')),
        );
      }
    } finally {
      if (mounted) setState(() => _busyDocId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppStateProvider>();
    final lang = state.language;
    final preps = state.preparations;

    _selectedPrepId ??= state.selectedPreparation?.id;
    PreparationModel? activePrep;
    for (final p in preps) {
      if (p.id == _selectedPrepId) {
        activePrep = p;
        break;
      }
    }
    final checklistItems = activePrep?.checklistItems ?? [];
    if (_selectedReqId != null &&
        !checklistItems.any((i) => i.requirementId == _selectedReqId)) {
      _selectedReqId = null;
    }

    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const SectionHeader(
          title: 'My Documents & OCR Checker',
          subtitle:
              'Upload document images or PDFs to your private vault for automatic text extraction, readability checks, and checklist comparison.',
        ),
        const SizedBox(height: 14),
        const DisclaimerBanner(
          text: AppConstants.ocrDisclaimer,
          icon: Icons.warning_amber_rounded,
          warningStyle: true,
        ),
        const SizedBox(height: 20),

        // Upload Box
        Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Upload Document for Preliminary OCR Check',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Supported formats: PDF, PNG, JPG, JPEG, WEBP, TIFF (max 10 MB). Files are stored privately under your citizen account only.',
                  style: TextStyle(fontSize: 13, color: CivicTheme.textSecondary),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 14,
                  runSpacing: 14,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SizedBox(
                      width: 280,
                      child: DropdownButtonFormField<int?>(
                        initialValue: activePrep?.id,
                        decoration: const InputDecoration(
                          labelText: 'Link to Service Preparation',
                          prefixIcon: Icon(Icons.folder_outlined),
                        ),
                        items: [
                          const DropdownMenuItem<int?>(
                            value: null,
                            child: Text('General Document (Unlinked)'),
                          ),
                          ...preps.map(
                            (p) => DropdownMenuItem<int?>(
                              value: p.id,
                              child: Text(p.serviceNameFor(lang)),
                            ),
                          ),
                        ],
                        onChanged: (val) => setState(() {
                          _selectedPrepId = val;
                          _selectedReqId = null;
                        }),
                      ),
                    ),
                    if (checklistItems.isNotEmpty)
                      SizedBox(
                        width: 320,
                        child: DropdownButtonFormField<int?>(
                          initialValue: _selectedReqId,
                          decoration: const InputDecoration(
                            labelText: 'Checklist Requirement',
                            prefixIcon: Icon(Icons.checklist_rounded),
                          ),
                          items: [
                            const DropdownMenuItem<int?>(
                              value: null,
                              child: Text('Select requirement to compare...'),
                            ),
                            ...checklistItems.map(
                              (i) => DropdownMenuItem<int?>(
                                value: i.requirementId,
                                child: Text(
                                  i.titleFor(lang),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          ],
                          onChanged: (val) => setState(() => _selectedReqId = val),
                        ),
                      ),
                    FilledButton.icon(
                      onPressed: _uploading ? null : _pickAndUpload,
                      icon: _uploading
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.upload_file_rounded, size: 19),
                      label: Text(_uploading
                          ? 'Uploading & Running OCR...'
                          : 'Choose File & Run OCR'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 22),

        // Document List
        if (state.documents.isEmpty)
          const EmptyStateCard(
            icon: Icons.document_scanner_rounded,
            title: 'No Uploaded Documents Yet',
            description:
                'Upload scans or PDFs of your NIC, Birth Certificate, utility bill, or application forms above to preview extracted OCR text and check for missing fields.',
          )
        else
          for (final doc in state.documents)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: CivicTheme.softBlueBg,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              doc.mimeType.contains('pdf')
                                  ? Icons.picture_as_pdf_rounded
                                  : Icons.image_rounded,
                              color: CivicTheme.primaryBlue,
                              size: 26,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 10,
                                  runSpacing: 6,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text(
                                      doc.originalFilename,
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    StatusBadge(label: 'v${doc.version}'),
                                    if (doc.latestOcr != null)
                                      StatusBadge.fromStatus(
                                          doc.latestOcr!.preliminaryStatus),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${(doc.fileSizeBytes / 1024).toStringAsFixed(1)} KB'
                                  '${doc.requirementTitle != null ? ' • Checklist: ${doc.requirementTitle}' : ''}',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    color: CivicTheme.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Wrap(
                            spacing: 6,
                            children: [
                              IconButton(
                                tooltip: 'Download private copy',
                                onPressed: () => _downloadDocument(doc),
                                icon: const Icon(Icons.download_rounded),
                              ),
                              IconButton(
                                tooltip: 'Replace document',
                                onPressed: _busyDocId == doc.id
                                    ? null
                                    : () => _replaceDocument(doc),
                                icon: const Icon(Icons.swap_horiz_rounded),
                              ),
                              IconButton(
                                tooltip: 'Re-run OCR check',
                                onPressed: _busyDocId == doc.id
                                    ? null
                                    : () async {
                                        setState(() => _busyDocId = doc.id);
                                        try {
                                          await state.rerunOcr(doc.id);
                                        } finally {
                                          if (mounted) {
                                            setState(() => _busyDocId = null);
                                          }
                                        }
                                      },
                                icon: const Icon(Icons.refresh_rounded),
                              ),
                              IconButton(
                                tooltip: 'Delete document',
                                onPressed: _busyDocId == doc.id
                                    ? null
                                    : () => _deleteDocument(doc),
                                icon: const Icon(Icons.delete_outline_rounded,
                                    color: CivicTheme.statusDanger),
                              ),
                            ],
                          ),
                        ],
                      ),
                      if (doc.latestOcr != null) ...[
                        const SizedBox(height: 14),
                        const Divider(),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 12,
                          runSpacing: 8,
                          children: [
                            StatusBadge(
                              label: 'Engine: ${doc.latestOcr!.engineUsed}',
                              color: CivicTheme.primaryBlue,
                              bgColor: CivicTheme.softBlueBg,
                            ),
                            StatusBadge(
                              label:
                                  'OCR Confidence: ${(doc.latestOcr!.confidenceScore * 100).toStringAsFixed(0)}%',
                              color: CivicTheme.accentTeal,
                              bgColor: CivicTheme.softTealBg,
                            ),
                            StatusBadge.fromStatus(
                              doc.latestOcr!.isReadable
                                  ? 'Readable'
                                  : 'Needs Review',
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          doc.latestOcr!.summaryNotes,
                          style: const TextStyle(
                            fontSize: 13.5,
                            color: CivicTheme.textPrimary,
                            height: 1.45,
                          ),
                        ),
                        if (doc.latestOcr!.matchedKeywords.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              const Text(
                                'Matched indicators: ',
                                style: TextStyle(
                                    fontSize: 12, fontWeight: FontWeight.w700),
                              ),
                              ...doc.latestOcr!.matchedKeywords.map(
                                (kw) => StatusBadge(
                                  label: kw,
                                  color: CivicTheme.statusSuccess,
                                  bgColor: CivicTheme.statusSuccessBg,
                                ),
                              ),
                            ],
                          ),
                        ],
                        if (doc.latestOcr!.missingFields.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              const Text(
                                'Missing / Unverified Fields: ',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: CivicTheme.statusDanger,
                                ),
                              ),
                              ...doc.latestOcr!.missingFields.map(
                                (f) => StatusBadge(
                                  label: f,
                                  color: CivicTheme.statusDanger,
                                  bgColor: CivicTheme.statusDangerBg,
                                ),
                              ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 12),
                        ExpansionTile(
                          tilePadding: EdgeInsets.zero,
                          title: const Text(
                            'Extracted Text Preview',
                            style: TextStyle(
                                fontSize: 13.5, fontWeight: FontWeight.w700),
                          ),
                          children: [
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: CivicTheme.surfaceBg,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: CivicTheme.borderColor),
                              ),
                              child: SelectableText(
                                doc.latestOcr!.extractedText.trim().isEmpty
                                    ? '(No readable text extracted — consider uploading a higher-contrast scan or text-searchable PDF.)'
                                    : doc.latestOcr!.extractedText,
                                style: const TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 12.5,
                                  height: 1.45,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
      ],
    );
  }
}
