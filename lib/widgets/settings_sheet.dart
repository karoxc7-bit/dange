import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../controllers/editor_controller.dart';
import '../controllers/locale_controller.dart';
import '../controllers/auth_controller.dart';
import '../controllers/theme_controller.dart';
import '../l10n/app_language.dart';
import '../l10n/app_strings.dart';
import '../models/export_format.dart';
import '../models/project_record.dart';
import '../theme/app_theme.dart';
import 'glass_panel.dart';

void showSettingsSheet(BuildContext context) {
  final size = MediaQuery.sizeOf(context);
  final landscape = size.width > size.height;
  final panelWidth = landscape
      ? (size.width * 0.44).clamp(300.0, 380.0)
      : (size.width * 0.9).clamp(280.0, 400.0);

  Navigator.of(context).push(
    PageRouteBuilder<void>(
      opaque: false,
      barrierDismissible: true,
      barrierLabel: 'settings',
      barrierColor: Colors.black.withValues(alpha: 0.62),
      transitionDuration: AppTheme.anim,
      reverseTransitionDuration: AppTheme.animFast,
      pageBuilder: (ctx, animation, secondary) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: AppTheme.curve,
        );
        return Stack(
          fit: StackFit.expand,
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => Navigator.pop(ctx),
              child: const SizedBox.expand(),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(1, 0),
                  end: Offset.zero,
                ).animate(curved),
                child: FadeTransition(
                  opacity: curved,
                  child: SizedBox(
                    width: panelWidth,
                    height: double.infinity,
                    child: Material(
                      color: Colors.transparent,
                      elevation: 24,
                      shadowColor: Colors.black,
                      borderRadius: const BorderRadius.horizontal(
                        left: Radius.circular(18),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: const _SettingsPanel(),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
}

class _SettingsPanel extends StatelessWidget {
  const _SettingsPanel();

  @override
  Widget build(BuildContext context) {
    final locale = context.watch<LocaleController>();
    final editor = context.watch<EditorController>();
    final auth = context.watch<AuthController>();
    final t = locale.strings;

    return GlassPanel(
      borderRadius: 18,
      blurSigma: 22,
      shadow: true,
      borderColor: AppTheme.glassBorder,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Accent strip
            Container(
              height: 3,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    AppTheme.accent.withValues(alpha: 0.15),
                    AppTheme.accent,
                    AppTheme.waveform.withValues(alpha: 0.7),
                    AppTheme.accent.withValues(alpha: 0.15),
                  ],
                ),
              ),
            ),
            _SettingsHeader(
              title: t.settings,
              subtitle: t.appTitle,
              closeTooltip: t.close,
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                children: [
                  _SettingsSection(
                    icon: Icons.folder_special_rounded,
                    title: t.projects,
                    subtitle: t.projectsHint,
                    child: _ProjectsSection(editor: editor, strings: t),
                  ),
                  const SizedBox(height: 16),
                  _SettingsSection(
                    icon: Icons.translate_rounded,
                    title: t.language,
                    subtitle: t.languageHint,
                    child: Column(
                      children: [
                        for (var i = 0; i < AppLanguage.values.length; i++) ...[
                          if (i > 0) const SizedBox(height: 8),
                          _LanguageTile(
                            language: AppLanguage.values[i],
                            selected: locale.language == AppLanguage.values[i],
                            onTap: () {
                              HapticFeedback.selectionClick();
                              locale.setLanguage(AppLanguage.values[i]);
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _SettingsSection(
                    icon: Icons.brightness_6_rounded,
                    title: t.appearance,
                    subtitle: t.appearanceHint,
                    child: _ThemeModeSegment(
                      isDark: context.watch<ThemeController>().isDark,
                      lightLabel: t.themeLight,
                      darkLabel: t.themeDark,
                      onChanged: (dark) {
                        HapticFeedback.selectionClick();
                        context.read<ThemeController>().setDark(dark);
                      },
                    ),
                  ),
                  const SizedBox(height: 16),
                  _SettingsSection(
                    icon: Icons.save_alt_rounded,
                    title: t.exportFormatTitle,
                    subtitle: t.exportFormatHint,
                    child: _ExportFormatSegment(
                      selected: locale.exportFormat,
                      mp3Title: t.formatMp3,
                      mp3Hint: t.formatMp3Hint,
                      wavTitle: t.formatWav,
                      wavHint: t.formatWavHint,
                      onChanged: (format) {
                        HapticFeedback.selectionClick();
                        locale.setExportFormat(format);
                      },
                    ),
                  ),
                  const SizedBox(height: 16),
                  _SettingsSection(
                    icon: Icons.person_rounded,
                    title: t.accountSection,
                    subtitle: auth.profile?.email ?? t.logout,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (auth.profile != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Text(
                              auth.profile!.fullName.isNotEmpty
                                  ? auth.profile!.fullName
                                  : auth.profile!.email,
                              style: TextStyle(
                                color: AppTheme.textPrimary,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                fontFamily: AppTheme.fontFamily,
                              ),
                            ),
                          ),
                        _ProjectActionButton(
                          icon: Icons.logout_rounded,
                          label: t.logout,
                          onTap: () async {
                            HapticFeedback.selectionClick();
                            Navigator.of(context).pop();
                            await context.read<AuthController>().signOut();
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              child: Text(
                '${t.appTitle}  ·  Studio',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppTheme.textMuted.withValues(alpha: 0.85),
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.4,
                  fontFamily: AppTheme.fontFamily,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProjectsSection extends StatelessWidget {
  const _ProjectsSection({required this.editor, required this.strings});

  final EditorController editor;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    // Always show actions — SQLite is opened lazily / retried when tapped.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (editor.hasOpenProject) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              color: AppTheme.palette.isDark
                  ? AppTheme.surfaceRaised.withValues(alpha: 0.7)
                  : AppTheme.accent.withValues(alpha: 0.1),
              border: Border.all(
                color: AppTheme.palette.isDark
                    ? AppTheme.border
                    : AppTheme.accent.withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.radio_button_checked_rounded,
                  size: 14,
                  color: AppTheme.accent,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${strings.currentProject}: ${editor.currentProjectName ?? ''}',
                    style: TextStyle(
                      color: AppTheme.textPrimary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      fontFamily: AppTheme.fontFamily,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
        Row(
          children: [
            Expanded(
              child: _ProjectActionButton(
                icon: Icons.note_add_rounded,
                label: strings.newProject,
                filled: true,
                onTap: () async {
                  HapticFeedback.selectionClick();
                  await editor.createNewProject();
                  if (context.mounted && editor.hasOpenProject) {
                    Navigator.of(context).pop();
                  }
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _ProjectActionButton(
                icon: Icons.save_rounded,
                label: strings.saveProject,
                onTap: () async {
                  HapticFeedback.selectionClick();
                  await editor.saveCurrentProject();
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _ProjectActionButton(
          icon: Icons.folder_open_rounded,
          label: strings.browseProjects,
          filled: true,
          onTap: () => _openProjectsBrowser(context),
        ),
        const SizedBox(height: 6),
        Text(
          strings.browseProjectsHint,
          style: TextStyle(
            color: AppTheme.textMuted,
            fontSize: 11,
            fontFamily: AppTheme.fontFamily,
          ),
        ),
      ],
    );
  }

  Future<void> _openProjectsBrowser(BuildContext context) async {
    HapticFeedback.selectionClick();
    final ok = await editor.ensureProjectsReady();
    if (!context.mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(strings.projectsUnavailable),
          backgroundColor: AppTheme.surfaceRaised,
        ),
      );
      return;
    }
    await editor.refreshProjects();
    if (!context.mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => _ProjectsBrowserSheet(
        editor: editor,
        strings: strings,
        onCloseSettings: () {
          Navigator.of(ctx).pop();
          if (context.mounted) Navigator.of(context).pop();
        },
      ),
    );
  }
}

/// Full saved-projects browser: list, export, import.
class _ProjectsBrowserSheet extends StatelessWidget {
  const _ProjectsBrowserSheet({
    required this.editor,
    required this.strings,
    required this.onCloseSettings,
  });

  final EditorController editor;
  final AppStrings strings;
  final VoidCallback onCloseSettings;

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height * 0.78;

    return SizedBox(
      height: height,
      child: Consumer<EditorController>(
        builder: (context, ed, _) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
                child: Row(
                  children: [
                    Icon(
                      Icons.folder_special_rounded,
                      color: AppTheme.accent,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            strings.savedProjectsTitle,
                            style: TextStyle(
                              color: AppTheme.textPrimary,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              fontFamily: AppTheme.fontFamily,
                            ),
                          ),
                          Text(
                            strings.exportProjectHint,
                            style: TextStyle(
                              color: AppTheme.textMuted,
                              fontSize: 11,
                              fontFamily: AppTheme.fontFamily,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: strings.close,
                      onPressed: () => Navigator.pop(context),
                      icon: Icon(Icons.close_rounded),
                      color: AppTheme.textSecondary,
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: _ProjectActionButton(
                  icon: Icons.file_open_rounded,
                  label: strings.importProject,
                  filled: true,
                  onTap: () async {
                    HapticFeedback.selectionClick();
                    await ed.importProjectPackage();
                    onCloseSettings();
                  },
                ),
              ),
              Divider(height: 1, color: AppTheme.border),
              Expanded(
                child: ed.savedProjects.isEmpty
                    ? Center(
                        child: Text(
                          strings.noProjectsYet,
                          style: TextStyle(
                            color: AppTheme.textMuted,
                            fontFamily: AppTheme.fontFamily,
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                        itemCount: ed.savedProjects.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (context, i) {
                          final project = ed.savedProjects[i];
                          return _ProjectListTile(
                            project: project,
                            active: ed.currentProjectId == project.id,
                            strings: strings,
                            onOpen: () async {
                              HapticFeedback.selectionClick();
                              await ed.openProject(project.id);
                              onCloseSettings();
                            },
                            onExport: () async {
                              HapticFeedback.selectionClick();
                              await ed.exportProjectPackage(
                                projectId: project.id,
                              );
                            },
                            onDetails: () =>
                                _showProjectDetails(context, ed, project),
                            onDelete: () =>
                                _confirmDelete(context, ed, project),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    EditorController ed,
    ProjectRecord project,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surfaceAlt,
        title: Text(
          strings.deleteProject,
          style: TextStyle(
            color: AppTheme.textPrimary,
            fontFamily: AppTheme.fontFamily,
          ),
        ),
        content: Text(
          '${strings.confirmDeleteProject}\n«${project.name}»',
          style: TextStyle(
            color: AppTheme.textSecondary,
            fontFamily: AppTheme.fontFamily,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(strings.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppTheme.danger),
            child: Text(strings.deleteProject),
          ),
        ],
      ),
    );
    if (ok == true) {
      await ed.deleteProject(project.id);
    }
  }

  Future<void> _showProjectDetails(
    BuildContext context,
    EditorController ed,
    ProjectRecord project,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppTheme.surfaceAlt,
      useRootNavigator: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        final updated = project.updatedAt;
        final created = project.createdAt;
        String fmt(DateTime d) =>
            '${d.day.toString().padLeft(2, '0')}/'
            '${d.month.toString().padLeft(2, '0')}/'
            '${d.year}  '
            '${d.hour.toString().padLeft(2, '0')}:'
            '${d.minute.toString().padLeft(2, '0')}';

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppTheme.border,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  project.name,
                  style: TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    fontFamily: AppTheme.fontFamily,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  project.hasAudio ? strings.withAudio : strings.effectsOnly,
                  style: TextStyle(
                    color: project.hasAudio
                        ? AppTheme.success
                        : AppTheme.textMuted,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    fontFamily: AppTheme.fontFamily,
                  ),
                ),
                const SizedBox(height: 14),
                _DetailRow(label: strings.projectName, value: project.name),
                if (project.sourceFileName != null)
                  _DetailRow(label: 'Audio', value: project.sourceFileName!),
                _DetailRow(label: 'Created', value: fmt(created)),
                _DetailRow(label: 'Updated', value: fmt(updated)),
                if (project.presetId != null)
                  _DetailRow(label: 'Preset', value: project.presetId!),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          Navigator.pop(ctx);
                          await ed.openProject(project.id);
                          onCloseSettings();
                        },
                        icon: const Icon(Icons.folder_open_rounded, size: 16),
                        label: Text(strings.openProject),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () async {
                          Navigator.pop(ctx);
                          await ed.exportProjectPackage(projectId: project.id);
                        },
                        icon: const Icon(Icons.ios_share_rounded, size: 16),
                        label: Text(strings.exportProject),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 78,
            child: Text(
              label,
              style: TextStyle(
                color: AppTheme.textMuted,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                fontFamily: AppTheme.fontFamily,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                fontFamily: AppTheme.fontFamily,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProjectActionButton extends StatelessWidget {
  const _ProjectActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.filled = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(11),
        child: Ink(
          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(11),
            gradient: filled
                ? LinearGradient(
                    colors: AppTheme.palette.isDark
                        ? [
                            AppTheme.surfaceRaised,
                            AppTheme.surfaceAlt,
                          ]
                        : [
                            AppTheme.accent.withValues(alpha: 0.4),
                            AppTheme.accent.withValues(alpha: 0.2),
                          ],
                  )
                : null,
            color: filled
                ? null
                : AppTheme.surfaceRaised.withValues(alpha: 0.55),
            border: Border.all(
              color: filled
                  ? AppTheme.accent.withValues(
                      alpha: AppTheme.palette.isDark ? 0.45 : 0.65,
                    )
                  : AppTheme.border.withValues(alpha: 0.85),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 15,
                color: filled ? AppTheme.accent : AppTheme.textSecondary,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(
                    color: filled
                        ? AppTheme.textPrimary
                        : AppTheme.textSecondary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    fontFamily: AppTheme.fontFamily,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProjectListTile extends StatelessWidget {
  const _ProjectListTile({
    required this.project,
    required this.active,
    required this.strings,
    required this.onOpen,
    required this.onExport,
    required this.onDetails,
    required this.onDelete,
  });

  final ProjectRecord project;
  final bool active;
  final AppStrings strings;
  final VoidCallback onOpen;
  final VoidCallback onExport;
  final VoidCallback onDetails;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final updated = project.updatedAt;
    final stamp =
        '${updated.day.toString().padLeft(2, '0')}/'
        '${updated.month.toString().padLeft(2, '0')} '
        '${updated.hour.toString().padLeft(2, '0')}:'
        '${updated.minute.toString().padLeft(2, '0')}';

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onDetails,
        borderRadius: BorderRadius.circular(12),
        child: Ink(
          padding: const EdgeInsets.fromLTRB(10, 10, 6, 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: active
                ? (AppTheme.palette.isDark
                      ? AppTheme.surfaceRaised
                      : AppTheme.accent.withValues(alpha: 0.14))
                : AppTheme.surfaceRaised.withValues(alpha: 0.45),
            border: Border.all(
              color: active
                  ? AppTheme.accent.withValues(
                      alpha: AppTheme.palette.isDark ? 0.4 : 0.55,
                    )
                  : AppTheme.border.withValues(alpha: 0.85),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(10),
                      color: active
                          ? (AppTheme.palette.isDark
                                ? AppTheme.surfaceAlt
                                : AppTheme.accent.withValues(alpha: 0.2))
                          : AppTheme.surfaceRaised,
                    ),
                    child: Icon(
                      project.hasAudio
                          ? Icons.audiotrack_rounded
                          : Icons.tune_rounded,
                      size: 16,
                      color: active ? AppTheme.accent : AppTheme.textMuted,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          project.name,
                          style: TextStyle(
                            color: active
                                ? AppTheme.textPrimary
                                : AppTheme.textSecondary,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            fontFamily: AppTheme.fontFamily,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          [
                            stamp,
                            project.hasAudio
                                ? strings.withAudio
                                : strings.effectsOnly,
                            if (project.sourceFileName != null)
                              project.sourceFileName!,
                          ].join('  ·  '),
                          style: TextStyle(
                            color: AppTheme.textMuted,
                            fontSize: 10.5,
                            fontFamily: AppTheme.fontFamily,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: strings.projectDetails,
                    onPressed: onDetails,
                    icon: Icon(Icons.info_outline_rounded, size: 18),
                    color: AppTheme.textSecondary,
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  _MiniAction(
                    label: strings.openProject,
                    color: AppTheme.accent,
                    onTap: onOpen,
                  ),
                  const SizedBox(width: 6),
                  _MiniAction(
                    label: strings.exportProject,
                    color: AppTheme.waveform,
                    onTap: onExport,
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: strings.deleteProject,
                    onPressed: onDelete,
                    icon: Icon(Icons.delete_outline_rounded, size: 18),
                    color: AppTheme.danger.withValues(alpha: 0.85),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniAction extends StatelessWidget {
  const _MiniAction({
    required this.label,
    required this.color,
    required this.onTap,
  });

  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            color: color.withValues(alpha: 0.12),
            border: Border.all(color: color.withValues(alpha: 0.4)),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              fontFamily: AppTheme.fontFamily,
            ),
          ),
        ),
      ),
    );
  }
}

class _SettingsHeader extends StatelessWidget {
  const _SettingsHeader({
    required this.title,
    required this.subtitle,
    required this.closeTooltip,
  });

  final String title;
  final String subtitle;
  final String closeTooltip;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 12),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.accent.withValues(alpha: 0.4)),
              boxShadow: AppTheme.softGlow(AppTheme.accent, alpha: 0.22),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(11),
              child: Image.asset('assets/app_icon.png', fit: BoxFit.cover),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    fontFamily: AppTheme.fontFamily,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    color: AppTheme.textMuted,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    fontFamily: AppTheme.fontFamily,
                  ),
                ),
              ],
            ),
          ),
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => Navigator.pop(context),
              borderRadius: BorderRadius.circular(10),
              child: Tooltip(
                message: closeTooltip,
                child: Ink(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    color: AppTheme.surfaceRaised,
                    border: Border.all(color: AppTheme.border),
                  ),
                  child: Icon(
                    Icons.close_rounded,
                    size: 18,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
        ],
      ),
    );
  }
}

class _SettingsSection extends StatelessWidget {
  const _SettingsSection({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final dark = AppTheme.palette.isDark;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dark
              ? [
                  AppTheme.surfaceRaised.withValues(alpha: 0.72),
                  AppTheme.surface.withValues(alpha: 0.58),
                  AppTheme.bg.withValues(alpha: 0.5),
                ]
              : [
                  AppTheme.surfaceAlt.withValues(alpha: 0.95),
                  AppTheme.bg.withValues(alpha: 0.55),
                ],
        ),
        border: Border.all(
          color: AppTheme.border.withValues(alpha: dark ? 0.95 : 0.85),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: dark ? 0.45 : 0.22),
            blurRadius: dark ? 16 : 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(9),
                  color: AppTheme.accent.withValues(alpha: dark ? 0.14 : 0.14),
                  border: Border.all(
                    color: AppTheme.accent.withValues(
                      alpha: dark ? 0.35 : 0.35,
                    ),
                  ),
                ),
                child: Icon(icon, size: 15, color: AppTheme.accent),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: AppTheme.textPrimary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        fontFamily: AppTheme.fontFamily,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: AppTheme.textMuted,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        fontFamily: AppTheme.fontFamily,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _ThemeModeSegment extends StatelessWidget {
  const _ThemeModeSegment({
    required this.isDark,
    required this.lightLabel,
    required this.darkLabel,
    required this.onChanged,
  });

  final bool isDark;
  final String lightLabel;
  final String darkLabel;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppTheme.surfaceRaised.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.glassBorder),
      ),
      child: Row(
        children: [
          Expanded(
            child: _ThemeChip(
              icon: Icons.light_mode_rounded,
              label: lightLabel,
              selected: !isDark,
              onTap: () => onChanged(false),
            ),
          ),
          Expanded(
            child: _ThemeChip(
              icon: Icons.dark_mode_rounded,
              label: darkLabel,
              selected: isDark,
              onTap: () => onChanged(true),
            ),
          ),
        ],
      ),
    );
  }
}

class _ThemeChip extends StatelessWidget {
  const _ThemeChip({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dark = AppTheme.palette.isDark;
    return Material(
      color: selected
          ? (dark ? AppTheme.surfaceRaised : AppTheme.accent)
          : Colors.transparent,
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9),
        child: AnimatedContainer(
          duration: AppTheme.animFast,
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(9),
            border: selected && dark
                ? Border.all(color: AppTheme.accent.withValues(alpha: 0.55))
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: selected
                    ? (dark ? AppTheme.accent : AppTheme.accentOn)
                    : AppTheme.textSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: selected
                      ? (dark ? AppTheme.textPrimary : AppTheme.accentOn)
                      : AppTheme.textPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  fontFamily: AppTheme.fontFamily,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ExportFormatSegment extends StatelessWidget {
  const _ExportFormatSegment({
    required this.selected,
    required this.mp3Title,
    required this.mp3Hint,
    required this.wavTitle,
    required this.wavHint,
    required this.onChanged,
  });

  final ExportFormat selected;
  final String mp3Title;
  final String mp3Hint;
  final String wavTitle;
  final String wavHint;
  final ValueChanged<ExportFormat> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: AppTheme.bg.withValues(alpha: 0.65),
            border: Border.all(color: AppTheme.borderSoft),
          ),
          child: Row(
            children: [
              Expanded(
                child: _FormatChip(
                  title: mp3Title,
                  icon: Icons.audio_file_rounded,
                  selected: selected == ExportFormat.mp3,
                  onTap: () => onChanged(ExportFormat.mp3),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: _FormatChip(
                  title: wavTitle,
                  icon: Icons.graphic_eq_rounded,
                  selected: selected == ExportFormat.wav,
                  onTap: () => onChanged(ExportFormat.wav),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        AnimatedSwitcher(
          duration: AppTheme.animFast,
          child: Align(
            key: ValueKey(selected),
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              selected == ExportFormat.mp3 ? mp3Hint : wavHint,
              style: TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                fontFamily: AppTheme.fontFamily,
                height: 1.35,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _FormatChip extends StatelessWidget {
  const _FormatChip({
    required this.title,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(11),
        child: AnimatedContainer(
          duration: AppTheme.animFast,
          curve: AppTheme.curve,
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(11),
            gradient: selected
                ? LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: AppTheme.palette.isDark
                        ? [
                            AppTheme.surfaceRaised,
                            AppTheme.surfaceAlt,
                          ]
                        : [
                            AppTheme.accent.withValues(alpha: 0.35),
                            AppTheme.accent.withValues(alpha: 0.18),
                          ],
                  )
                : null,
            color: selected ? null : Colors.transparent,
            border: Border.all(
              color: selected
                  ? (AppTheme.palette.isDark
                        ? AppTheme.accent.withValues(alpha: 0.45)
                        : AppTheme.accent.withValues(alpha: 0.7))
                  : Colors.transparent,
            ),
            boxShadow: selected && !AppTheme.palette.isDark
                ? AppTheme.softGlow(AppTheme.accent, alpha: 0.2)
                : null,
          ),
          child: Column(
            children: [
              Icon(
                icon,
                size: 18,
                color: selected ? AppTheme.accent : AppTheme.textMuted,
              ),
              const SizedBox(height: 6),
              Text(
                title,
                style: TextStyle(
                  color: selected
                      ? AppTheme.textPrimary
                      : AppTheme.textSecondary,
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                  fontFamily: AppTheme.fontFamily,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LanguageTile extends StatelessWidget {
  const _LanguageTile({
    required this.language,
    required this.selected,
    required this.onTap,
  });

  final AppLanguage language;
  final bool selected;
  final VoidCallback onTap;

  String get _codeLabel => switch (language) {
    AppLanguage.kurdish => 'CKB',
    AppLanguage.arabic => 'AR',
    AppLanguage.english => 'EN',
  };

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: AppTheme.animFast,
          curve: AppTheme.curve,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: selected
                ? (AppTheme.palette.isDark
                      ? AppTheme.surfaceRaised
                      : AppTheme.accent.withValues(alpha: 0.14))
                : AppTheme.surfaceRaised.withValues(alpha: 0.5),
            border: Border.all(
              color: selected
                  ? AppTheme.accent.withValues(
                      alpha: AppTheme.palette.isDark ? 0.4 : 0.55,
                    )
                  : AppTheme.border.withValues(alpha: 0.85),
              width: selected ? 1.3 : 1,
            ),
          ),
          child: Row(
            children: [
              AnimatedContainer(
                duration: AppTheme.animFast,
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  gradient: selected && !AppTheme.palette.isDark
                      ? LinearGradient(
                          colors: [
                            AppTheme.accent.withValues(alpha: 0.45),
                            AppTheme.accent.withValues(alpha: 0.2),
                          ],
                        )
                      : null,
                  color: selected
                      ? (AppTheme.palette.isDark
                            ? AppTheme.surfaceAlt
                            : null)
                      : AppTheme.surfaceRaised,
                  border: Border.all(
                    color: selected
                        ? AppTheme.accent.withValues(
                            alpha: AppTheme.palette.isDark ? 0.45 : 0.65,
                          )
                        : AppTheme.border,
                  ),
                ),
                child: Text(
                  _codeLabel,
                  style: TextStyle(
                    color: selected
                        ? AppTheme.textPrimary
                        : AppTheme.textSecondary,
                    fontWeight: FontWeight.w800,
                    fontSize: 10,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  language.nativeLabel,
                  style: TextStyle(
                    color: selected
                        ? AppTheme.textPrimary
                        : AppTheme.textSecondary,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    fontFamily: AppTheme.fontFamily,
                  ),
                ),
              ),
              AnimatedOpacity(
                duration: AppTheme.animFast,
                opacity: selected ? 1 : 0,
                child: Container(
                  width: 22,
                  height: 22,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppTheme.accent.withValues(alpha: 0.2),
                  ),
                  child: Icon(
                    Icons.check_rounded,
                    size: 14,
                    color: AppTheme.accent,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Top-right settings launcher using the app icon art.
class SettingsIconButton extends StatelessWidget {
  const SettingsIconButton({super.key, this.dense = false});

  final bool dense;

  @override
  Widget build(BuildContext context) {
    final t = context.watch<LocaleController>().strings;
    final size = dense ? 30.0 : 34.0;

    return Tooltip(
      message: t.settings,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => showSettingsSheet(context),
          borderRadius: BorderRadius.circular(10),
          child: Ink(
            width: size,
            height: size,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppTheme.accent.withValues(alpha: 0.5)),
              boxShadow: AppTheme.softGlow(AppTheme.accent, alpha: 0.2),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(9),
              child: Image.asset(
                'assets/app_icon.png',
                fit: BoxFit.cover,
                filterQuality: FilterQuality.medium,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
