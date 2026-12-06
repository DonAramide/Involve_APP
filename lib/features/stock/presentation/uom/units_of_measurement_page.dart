import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:involve_app/core/services/finance_api_client.dart';
import 'package:involve_app/core/utils/app_config.dart';
import 'package:involve_app/core/widgets/invify_loading_indicator.dart';
import 'package:involve_app/features/settings/domain/services/security_service.dart';
import 'package:involve_app/features/stock/data/datasources/app_database.dart';
import 'package:involve_app/features/stock/data/uom/uom_local_data_source.dart';
import 'package:involve_app/features/stock/data/uom/uom_remote_data_source.dart';
import 'package:involve_app/features/stock/data/uom/uom_repository_impl.dart';
import 'package:involve_app/features/stock/domain/uom/uom_entities.dart';
import 'package:involve_app/features/stock/domain/uom/uom_exceptions.dart';
import 'package:involve_app/features/stock/domain/uom/uom_repository.dart';

/// Inventory Settings → Units of Measurement (Flutter F1).
class UnitsOfMeasurementPage extends StatefulWidget {
  final UomRepository? repository;
  final bool systemPasswordVerified;
  final String? staffRole;

  const UnitsOfMeasurementPage({
    super.key,
    this.repository,
    this.systemPasswordVerified = true,
    this.staffRole,
  });

  @override
  State<UnitsOfMeasurementPage> createState() => _UnitsOfMeasurementPageState();
}

class _UnitsOfMeasurementPageState extends State<UnitsOfMeasurementPage> {
  late final UomRepository _repo;
  late final bool _canManage;

  UomSettingsSnapshot? _snapshot;
  String? _error;
  bool _loading = true;
  bool _saving = false;
  String? _selectedCategoryId;

  @override
  void initState() {
    super.initState();
    _canManage = UomAccessPolicy.canManage(
      staffRole: widget.staffRole,
      systemPasswordVerified: widget.systemPasswordVerified,
    );
    _repo = widget.repository ?? _defaultRepository();
    _load();
  }

  UomRepository _defaultRepository() {
    final sl = GetIt.instance;
    final db = sl.isRegistered<AppDatabase>() ? sl<AppDatabase>() : AppDatabase();
    FinanceApiClient api;
    if (sl.isRegistered<FinanceApiClient>()) {
      api = sl<FinanceApiClient>();
    } else {
      api = FinanceApiClient(
        baseUrl: AppConfig.baseUrl,
        getToken: () => SecurityService().getOfflineToken(),
        getTenantId: () => SecurityService().getTenantId(),
      );
    }
    return UomRepositoryImpl.create(
      remote: UomRemoteDataSourceImpl(api),
      local: UomLocalDataSourceImpl(db),
      canManage: () => _canManage,
    );
  }

  Future<void> _load({bool forceRefresh = false}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final snap = await _repo.getSettings(forceRefresh: forceRefresh);
      if (!mounted) return;
      setState(() {
        _snapshot = snap;
        _selectedCategoryId ??= snap.categories.isNotEmpty ? snap.categories.first.id : null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      final hadSnapshot = _snapshot != null;
      setState(() {
        _error = e.toString();
        _loading = false;
        if (e is UomPersistenceUnavailableException) {
          // Keep showing prior cache if any, but force error surface for 503.
        }
      });
      if (hadSnapshot) {
        _toast(e.toString());
      }
    }
  }

  Future<void> _runMutation(Future<void> Function() op) async {
    if (!_canManage) {
      _toast('You do not have permission to change unit settings.');
      return;
    }
    setState(() => _saving = true);
    try {
      await op();
      final snap = await _repo.getSettings(forceRefresh: true);
      if (!mounted) return;
      setState(() {
        _snapshot = snap;
        _saving = false;
      });
    } on UomOfflineMutationException catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      _toast(e.message);
    } on UomPersistenceUnavailableException catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      _toast(e.message);
    } on UomForbiddenException catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      _toast(e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      _toast(e.toString());
    }
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  UomCategory? _selectedCategory(UomSettingsSnapshot snap) {
    if (_selectedCategoryId != null) {
      for (final c in snap.categories) {
        if (c.id == _selectedCategoryId) return c;
      }
    }
    return snap.categories.isEmpty ? null : snap.categories.first;
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= 800;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Units of Measurement'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loading || _saving ? null : () => _load(forceRefresh: true),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _buildBody(isWide),
    );
  }

  Widget _buildBody(bool isWide) {
    if (_loading && _snapshot == null) {
      return const InvifyLoadingIndicator(message: 'LOADING UNIT SETTINGS...');
    }
    if (_error != null && _snapshot == null) {
      return _ErrorState(message: _error!, onRetry: () => _load(forceRefresh: true));
    }
    final snap = _snapshot;
    if (snap == null || snap.isEmpty) {
      return _EmptyState(onRetry: () => _load(forceRefresh: true));
    }

    final selected = _selectedCategory(snap);
    final units = selected == null ? <UomUnit>[] : snap.unitsForCategory(selected.id);
    final editable = _canManage && !snap.isOffline;

    return Column(
      children: [
        if (snap.fromCache || snap.isOffline)
          _StatusBanner(
            icon: snap.isOffline ? Icons.cloud_off : Icons.cached,
            message: snap.isOffline
                ? 'Offline — showing cached catalog (read-only). Reconnect to change settings.'
                : 'Showing cached catalog from ${snap.fetchedAt?.toLocal() ?? 'earlier'}.',
          ),
        if (!_canManage)
          const _StatusBanner(
            icon: Icons.lock_outline,
            message: 'View only — management requires an authorized role.',
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Inventory Settings · ${snap.categories.length} categories · ${snap.units.length} units',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
              if (editable) ...[
                OutlinedButton(
                  onPressed: _saving ? null : () => _runMutation(() => _repo.setAllCategoriesEnabled(true)),
                  child: const Text('Enable all'),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: _saving ? null : () => _runMutation(() => _repo.setAllCategoriesEnabled(false)),
                  child: const Text('Disable all'),
                ),
              ],
            ],
          ),
        ),
        if (_saving) const LinearProgressIndicator(minHeight: 2),
        Expanded(
          child: isWide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      width: 320,
                      child: _CategoryList(
                        categories: snap.categories,
                        selectedId: selected?.id,
                        canManage: editable,
                        onSelect: (id) => setState(() => _selectedCategoryId = id),
                        onToggle: (cat, enabled) => _runMutation(
                          () => _repo.setCategoryEnabled(categoryId: cat.id, enabled: enabled),
                        ),
                      ),
                    ),
                    const VerticalDivider(width: 1),
                    Expanded(
                      child: _UnitPane(
                        category: selected,
                        units: units,
                        canManage: editable,
                        onToggleEnabled: (u, v) => _runMutation(
                          () => _repo.patchUnit(unitId: u.id, enabled: v),
                        ),
                        onToggleFractional: (u, v) => _runMutation(
                          () => _repo.patchUnit(unitId: u.id, allowsFractional: v),
                        ),
                      ),
                    ),
                  ],
                )
              : Column(
                  children: [
                    SizedBox(
                      height: MediaQuery.sizeOf(context).height * 0.32,
                      child: _CategoryList(
                        categories: snap.categories,
                        selectedId: selected?.id,
                        canManage: editable,
                        onSelect: (id) => setState(() => _selectedCategoryId = id),
                        onToggle: (cat, enabled) => _runMutation(
                          () => _repo.setCategoryEnabled(categoryId: cat.id, enabled: enabled),
                        ),
                      ),
                    ),
                    const Divider(height: 1),
                    Expanded(
                      child: _UnitPane(
                        category: selected,
                        units: units,
                        canManage: editable,
                        onToggleEnabled: (u, v) => _runMutation(
                          () => _repo.patchUnit(unitId: u.id, enabled: v),
                        ),
                        onToggleFractional: (u, v) => _runMutation(
                          () => _repo.patchUnit(unitId: u.id, allowsFractional: v),
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _StatusBanner extends StatelessWidget {
  final IconData icon;
  final String message;

  const _StatusBanner({required this.icon, required this.message});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            Icon(icon, size: 20),
            const SizedBox(width: 12),
            Expanded(child: Text(message, style: Theme.of(context).textTheme.bodySmall)),
          ],
        ),
      ),
    );
  }
}

class _CategoryList extends StatelessWidget {
  final List<UomCategory> categories;
  final String? selectedId;
  final bool canManage;
  final ValueChanged<String> onSelect;
  final void Function(UomCategory cat, bool enabled) onToggle;

  const _CategoryList({
    required this.categories,
    required this.selectedId,
    required this.canManage,
    required this.onSelect,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      itemCount: categories.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final cat = categories[index];
        final selected = cat.id == selectedId;
        return ListTile(
          selected: selected,
          title: Text(cat.name),
          subtitle: Text(cat.code),
          onTap: () => onSelect(cat.id),
          trailing: Switch.adaptive(
            value: cat.enabled,
            onChanged: canManage ? (v) => onToggle(cat, v) : null,
          ),
        );
      },
    );
  }
}

class _UnitPane extends StatelessWidget {
  final UomCategory? category;
  final List<UomUnit> units;
  final bool canManage;
  final void Function(UomUnit u, bool v) onToggleEnabled;
  final void Function(UomUnit u, bool v) onToggleFractional;

  const _UnitPane({
    required this.category,
    required this.units,
    required this.canManage,
    required this.onToggleEnabled,
    required this.onToggleFractional,
  });

  @override
  Widget build(BuildContext context) {
    if (category == null) {
      return const Center(child: Text('Select a category'));
    }
    if (units.isEmpty) {
      return Center(child: Text('No units in ${category!.name}'));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text(
            '${category!.name} · ${units.length} unit(s)',
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        Expanded(
          child: ListView.separated(
            itemCount: units.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final u = units[index];
              return ListTile(
                title: Text('${u.displayName} (${u.displayAbbreviation})'),
                subtitle: Text(
                  [
                    u.code,
                    u.unitType,
                    if (!u.isSystem) 'Custom',
                    'precision ${u.precision}',
                  ].join(' · '),
                ),
                trailing: Wrap(
                  spacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('On', style: TextStyle(fontSize: 10)),
                        Switch.adaptive(
                          value: u.enabled,
                          onChanged: canManage ? (v) => onToggleEnabled(u, v) : null,
                        ),
                      ],
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('Frac', style: TextStyle(fontSize: 10)),
                        Switch.adaptive(
                          value: u.allowsFractional,
                          onChanged: canManage ? (v) => onToggleFractional(u, v) : null,
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const _ErrorState({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 48),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final VoidCallback onRetry;
  const _EmptyState({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.straighten, size: 48),
            const SizedBox(height: 12),
            const Text('No measurement categories are available yet.', textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}
