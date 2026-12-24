import 'package:flutter/material.dart';
import 'Admin_Api.dart';

void main() {
  runApp(const LocalServiceAdminApp());
}

class LocalServiceAdminApp extends StatelessWidget {
  const LocalServiceAdminApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'LocalService Ethiopia — Admin',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF0F766E),
      ),
      home: const AdminRoot(),
    );
  }
}

class AdminRoot extends StatefulWidget {
  const AdminRoot({super.key});

  @override
  State<AdminRoot> createState() => _AdminRootState();
}

class _AdminRootState extends State<AdminRoot> {
  final _api = AdminApi();
  bool _checking = true;
  Map<String, dynamic>? _adminUser;

  @override
  void initState() {
    super.initState();
    _checkSession();
  }

  Future<void> _checkSession() async {
    final token = await _api.restoreToken();
    if (token != null && token.isNotEmpty) {
      try {
        final me = await _api.getMe();
        if (me['role'] == 'admin') {
          _adminUser = me;
        } else {
          await _api.logout();
        }
      } catch (_) {
        await _api.logout();
      }
    }
    if (mounted) setState(() => _checking = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_checking) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_adminUser == null) {
      return AdminLoginPage(
        api: _api,
        onSignedIn: (user) => setState(() => _adminUser = user),
      );
    }
    return AdminDashboardPage(
      api: _api,
      adminUser: _adminUser!,
      onLogout: () async {
        await _api.logout();
        setState(() => _adminUser = null);
      },
    );
  }
}

class AdminLoginPage extends StatefulWidget {
  const AdminLoginPage({super.key, required this.api, required this.onSignedIn});
  final AdminApi api;
  final void Function(Map<String, dynamic> user) onSignedIn;

  @override
  State<AdminLoginPage> createState() => _AdminLoginPageState();
}

class _AdminLoginPageState extends State<AdminLoginPage> {
  final _phoneCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();
  bool _awaitingOtp = false;
  bool _loading = false;
  bool _obscurePassword = true;
  String? _error;

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _passCtrl.dispose();
    _otpCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (!_awaitingOtp) {
        await widget.api.beginLogin(_phoneCtrl.text, _passCtrl.text);
        setState(() => _awaitingOtp = true);
      } else {
        final user = await widget.api.verifyOtp(_otpCtrl.text);
        widget.onSignedIn(user);
      }
    } catch (e) {
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }
  Future<void> _openForgotPasswordDialog() async {
    final emailController = TextEditingController();
    final codeController = TextEditingController();
    final newPassController = TextEditingController();
    bool codeSent = false;
    bool busy = false;
    String? dialogError;
    String? dialogInfo;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          Future<void> sendCode() async {
            final email = emailController.text.trim();
            if (email.isEmpty || !email.contains('@')) {
              setDialogState(() => dialogError = 'Enter a valid email address.');
              return;
            }
            setDialogState(() {
              busy = true;
              dialogError = null;
              dialogInfo = null;
            });
            try {
              await widget.api.requestPasswordReset(email);
              setDialogState(() {
                codeSent = true;
                dialogInfo = 'Reset code sent! Check your email.';
              });
            } catch (e) {
              setDialogState(
                () => dialogError = e.toString().replaceFirst('Exception: ', ''),
              );
            } finally {
              setDialogState(() => busy = false);
            }
          }

          Future<void> confirmReset() async {
            final email = emailController.text.trim();
            final code = codeController.text.trim();
            final newPassword = newPassController.text;
            if (code.isEmpty || newPassword.length < 6) {
              setDialogState(
                () => dialogError =
                    'Enter the code and a password (min 6 characters).',
              );
              return;
            }
            setDialogState(() {
              busy = true;
              dialogError = null;
            });
            try {
              await widget.api.resetPassword(
                email: email,
                code: code,
                newPassword: newPassword,
              );
              if (dialogContext.mounted) Navigator.of(dialogContext).pop();
              if (!mounted) return;
              ScaffoldMessenger.of(this.context).showSnackBar(
                const SnackBar(
                  content: Text('Password reset! You can now sign in.'),
                ),
              );
            } catch (e) {
              setDialogState(
                () => dialogError = e.toString().replaceFirst('Exception: ', ''),
              );
            } finally {
              setDialogState(() => busy = false);
            }
          }

          return AlertDialog(
            title: const Text('Reset Admin Password'),
            content: SizedBox(
              width: 360,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: emailController,
                    enabled: !codeSent && !busy,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Admin Email',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  if (codeSent) ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: codeController,
                      enabled: !busy,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Reset Code',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: newPassController,
                      enabled: !busy,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'New Password',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                  if (dialogInfo != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      dialogInfo!,
                      style: const TextStyle(color: Colors.green, fontSize: 13),
                    ),
                  ],
                  if (dialogError != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      dialogError!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: busy ? null : () => Navigator.of(dialogContext).pop(),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: busy ? null : (codeSent ? confirmReset : sendCode),
                child: busy
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(codeSent ? 'Reset Password' : 'Send Code'),
              ),
            ],
          );
        },
      ),
    );

    Future<void>.delayed(const Duration(milliseconds: 400), () {
      emailController.dispose();
      codeController.dispose();
      newPassController.dispose();
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Card(
            margin: const EdgeInsets.all(24),
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'LocalService Admin',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _awaitingOtp
                        ? 'Enter the OTP sent for ${_phoneCtrl.text.trim()}'
                        : 'Sign in with an admin account',
                    style: TextStyle(color: cs.onSurfaceVariant),
                  ),
                  const SizedBox(height: 20),
                  if (_error != null) ...[
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: cs.errorContainer,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        _error!,
                        style: TextStyle(color: cs.onErrorContainer),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (!_awaitingOtp) ...[
                    TextField(
                      controller: _phoneCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Phone Number',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                                        TextField(
                      controller: _passCtrl,
                      obscureText: _obscurePassword,
                      decoration: InputDecoration(
                        labelText: 'Password',
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          tooltip: _obscurePassword
                              ? 'Show password'
                              : 'Hide password',
                          onPressed: () {
                            setState(() {
                              _obscurePassword = !_obscurePassword;
                            });
                          },
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                        ),
                      ),
                      onSubmitted: (_) => _submit(),
                    ),
                  ] else ...[
                    TextField(
                      controller: _otpCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'OTP Code',
                        border: OutlineInputBorder(),
                      ),
                      onSubmitted: (_) => _submit(),
                    ),
                  ],
                  const SizedBox(height: 18),
                  FilledButton(
                    onPressed: _loading ? null : _submit,
                    child: Text(
                      _loading
                          ? 'Please wait...'
                          : (_awaitingOtp ? 'Verify & Sign In' : 'Continue'),
                    ),
                  ),
                  const SizedBox(height: 8),
                    TextButton(
                      onPressed: _openForgotPasswordDialog,
                      child: const Text('Forgot Password?'),
                    ),

                  if (_awaitingOtp)
                    TextButton(
                      onPressed: _loading
                          ? null
                          : () => setState(() {
                                _awaitingOtp = false;
                                _otpCtrl.clear();
                                _error = null;
                              }),
                      child: const Text('Back'),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AdminDashboardPage extends StatefulWidget {
  const AdminDashboardPage({
    super.key,
    required this.api,
    required this.adminUser,
    required this.onLogout,
  });

  final AdminApi api;
  final Map<String, dynamic> adminUser;
  final VoidCallback onLogout;

  @override
  State<AdminDashboardPage> createState() => _AdminDashboardPageState();
}

class _AdminDashboardPageState extends State<AdminDashboardPage> {
  int _tab = 0;
  bool _loading = true;
  String? _error;
  String _search = '';

  Map<String, dynamic> _stats = {};
  List<dynamic> _users = [];
  List<dynamic> _requests = [];
  List<dynamic> _bookings = [];
  List<dynamic> _payments = [];
  List<dynamic> _categories = [];

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
  
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        widget.api.getStats(),
        widget.api.getUsers(search: _search),
        widget.api.getRequests(),
        widget.api.getBookings(),
        widget.api.getCategories(),
        widget.api.getPayments(),
      ]);
      _stats = results[0] as Map<String, dynamic>;
      _users = results[1] as List<dynamic>;
      _requests = results[2] as List<dynamic>;
      _bookings = results[3] as List<dynamic>;
      _categories = results[4] as List<dynamic>;
      _payments = results[5] as List<dynamic>;
    } catch (e) {
      _error = e.toString().replaceFirst('Exception: ', '');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggleVerify(Map<String, dynamic> user) async {
    final next = !(user['isVerified'] == true);
    try {
      await widget.api.setUserVerified(user['id'] as String, next);
      await _loadAll();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e')),
      );
    }
  }
    Future<void> _toggleSuspend(Map<String, dynamic> user) async {
    final next = !(user['isSuspended'] == true);
    try {
      await widget.api.setUserSuspended(user['id'] as String, next);
      await _loadAll();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e')),
      );
    }
  }


  Future<void> _addOrEditCategory([Map<String, dynamic>? existing]) async {
    final idCtrl = TextEditingController(text: existing?['id'] ?? '');
    final nameCtrl = TextEditingController(text: existing?['name'] ?? '');
    final descCtrl =
        TextEditingController(text: existing?['description'] ?? '');
    final iconCtrl =
        TextEditingController(text: existing?['iconKey'] ?? 'build');
    final priceCtrl = TextEditingController(
      text: existing?['typicalStartingPriceEtb']?.toString() ?? '400',
    );

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing == null ? 'Add Category' : 'Edit Category'),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (existing == null)
                TextField(
                  controller: idCtrl,
                  decoration: const InputDecoration(labelText: 'ID (e.g. cat_hvac)'),
                ),
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Name'),
              ),
              TextField(
                controller: descCtrl,
                decoration: const InputDecoration(labelText: 'Description'),
              ),
              TextField(
                controller: iconCtrl,
                decoration: const InputDecoration(labelText: 'Icon Key'),
              ),
              TextField(
                controller: priceCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Starting Price (ETB)'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (ok != true) return;
    final body = {
      if (existing == null) 'id': idCtrl.text.trim(),
      'name': nameCtrl.text.trim(),
      'description': descCtrl.text.trim(),
      'iconKey': iconCtrl.text.trim(),
      'typicalStartingPriceEtb': int.tryParse(priceCtrl.text.trim()) ?? 400,
    };

    try {
      if (existing == null) {
        await widget.api.createCategory(body);
      } else {
        await widget.api.updateCategory(existing['id'] as String, body);
      }
      await _loadAll();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('LocalService Admin — ${widget.adminUser['fullName'] ?? ''}'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loadAll,
            icon: const Icon(Icons.refresh),
          ),
          TextButton.icon(
            onPressed: widget.onLogout,
            icon: const Icon(Icons.logout),
            label: const Text('Logout'),
          ),
        ],
      ),
      body: Row(
        children: [
          NavigationRail(
            selectedIndex: _tab,
            onDestinationSelected: (i) => setState(() => _tab = i),
            labelType: NavigationRailLabelType.all,
            destinations: const [
              NavigationRailDestination(
                icon: Icon(Icons.dashboard_outlined),
                label: Text('Overview'),
              ),
              NavigationRailDestination(
                icon: Icon(Icons.people_outline),
                label: Text('Users'),
              ),
              NavigationRailDestination(
                icon: Icon(Icons.assignment_outlined),
                label: Text('Requests'),
              ),
              NavigationRailDestination(
                icon: Icon(Icons.work_outline),
                label: Text('Bookings'),
              ),
              NavigationRailDestination(
                icon: Icon(Icons.category_outlined),
                label: Text('Categories'),
              ),
              NavigationRailDestination(
                icon: Icon(Icons.payments_outlined),
                selectedIcon: Icon(Icons.payments),
                label: Text('Payments'),
              ),

            ],
          ),
          const VerticalDivider(width: 1),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? Center(child: Text('Error: $_error'))
                    : Padding(
                        padding: const EdgeInsets.all(20),
                        child: _buildTabContent(),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabContent() {
    switch (_tab) {
      case 0:
        return Wrap(
          spacing: 16,
          runSpacing: 16,
          children: [
            _statCard('Total Users', _stats['totalUsers']),
            _statCard('Active Providers', _stats['totalProviders']),
            _statCard('Pending Verifications', _stats['pendingVerifications']),
            _statCard('Service Requests', _stats['totalRequests']),
            _statCard('Total Bookings', _stats['totalBookings']),
            _statCard('Completed Bookings', _stats['completedBookings']),
          ],
        );
      case 1:
        return Column(
          children: [
            TextField(
              decoration: const InputDecoration(
                labelText: 'Search by name, phone, or email',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
              ),
              onSubmitted: (v) {
                _search = v;
                _loadAll();
              },
            ),
            const SizedBox(height: 12),
            Expanded(
              child: ListView.builder(
                itemCount: _users.length,
                  itemBuilder: (_, i) {
                  final u = _users[i] as Map<String, dynamic>;
                  final verified = u['isVerified'] == true;
                  final suspended = u['isSuspended'] == true;
                  final isAdmin = u['role'] == 'admin';
                  final skillCount = (u['skillCount'] as num?)?.toInt() ?? 0;

                  return Card(
                    child: ListTile(
                      onTap: () => _showUserDetails(u),
                      title: Text(
                        '${u['fullName']} (${u['role']})'
                        '${suspended ? ' · SUSPENDED' : ''}',
                      ),
                      subtitle: Text(
                        '${u['phone']} · ${u['email']} · ${u['subCity']}'
                        '${skillCount > 0 ? ' · $skillCount skill(s)' : ''}',
                      ),
                      trailing: isAdmin
                          ? null
                          : Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (skillCount > 0 || verified) ...[
                                  FilledButton.tonalIcon(
                                    onPressed: suspended
                                        ? null
                                        : () => _toggleVerify(u),
                                    icon: Icon(
                                      verified
                                          ? Icons.verified
                                          : Icons.verified_outlined,
                                    ),
                                    label: Text(
                                      verified ? 'Verified Pro' : 'Approve Pro',
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                ],
                                OutlinedButton.icon(
                                  onPressed: () => _toggleSuspend(u),
                                  icon: Icon(
                                    suspended
                                        ? Icons.lock_open_outlined
                                        : Icons.block_outlined,
                                  ),
                                  label: Text(suspended ? 'Unban' : 'Suspend'),
                                ),
                              ],
                            ),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      case 2:
        return ListView.builder(
          itemCount: _requests.length,
          itemBuilder: (_, i) {
            final r = _requests[i] as Map<String, dynamic>;
            return Card(
              child: ListTile(
                 onTap: () => _showRequestDetails(r),
                title: Text('${r['title']} (${r['categoryName']})'),
                subtitle: Text(
                  '${r['customerName']} · ${r['subCity']} · Status: ${r['status']}',
                ),
                trailing: Text(
                  (r['agreedPriceEtb'] ??
                              r['quotedPriceEtb'] ??
                              r['budgetHintEtb']) !=
                          null
                      ? 'ETB ${r['agreedPriceEtb'] ?? r['quotedPriceEtb'] ?? r['budgetHintEtb']}'
                      : '-',
                ),
              ),
            );
          },
        );
      case 3:
        return ListView.builder(
          itemCount: _bookings.length,
          itemBuilder: (_, i) {
            final b = _bookings[i] as Map<String, dynamic>;
            return Card(
              child: ListTile(
                 onTap: () => _showBookingDetails(b),
                title: Text('${b['serviceTitle']} — ETB ${b['agreedPriceEtb']}'),
                subtitle: Text(
                  'Customer: ${b['customerName']} · Pro: ${b['providerName']} · Status: ${b['status']}',
                ),
              ),
            );
          },
        );
      case 4:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FilledButton.icon(
              onPressed: () => _addOrEditCategory(),
              icon: const Icon(Icons.add),
              label: const Text('Add Category'),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: ListView.builder(
                itemCount: _categories.length,
                itemBuilder: (_, i) {
                  final c = _categories[i] as Map<String, dynamic>;
                  return Card(
                    child: ListTile(
                      title: Text('${c['name']} (${c['id']})'),
                      subtitle: Text(
                        '${c['description']} · ETB ${c['typicalStartingPriceEtb']}',
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            onPressed: () => _addOrEditCategory(c),
                            icon: const Icon(Icons.edit_outlined),
                          ),
                          IconButton(
                            onPressed: () async {
                              await widget.api.deleteCategory(c['id'] as String);
                              await _loadAll();
                            },
                            icon: const Icon(Icons.delete_outline),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        );
        case 5:
      default:
        return _buildPayments();
    }
  }

  Widget _statCard(String label, dynamic value) {
    return SizedBox(
      width: 220,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(fontSize: 13)),
              const SizedBox(height: 8),
              Text(
                '${value ?? 0}',
                style: Theme.of(context)
                    .textTheme
                    .headlineMedium
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
            ],
          ),
        ),
      ),
    );
  }
    Widget _buildPayments() {
    if (_payments.isEmpty) {
      return const Center(child: Text('No payments yet.'));
    }
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: _payments.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final p = _payments[i] as Map<String, dynamic>;
        final status = (p['status'] ?? 'pending').toString();
        final isPaid = status == 'paid';
        return Card(
          child: ListTile(
            leading: Icon(
              isPaid ? Icons.check_circle : Icons.schedule,
              color: isPaid ? Colors.green : Colors.orange,
            ),
            title: Text('${p['amountEtb'] ?? p['amount'] ?? 0} ETB · $status'),
            subtitle: Text(
              'TxRef: ${p['txRef'] ?? '-'}\nBooking: ${p['bookingId'] ?? '-'}',
            ),
            isThreeLine: true,
          ),
        );
      },
    );
  }
    void _showUserDetails(Map<String, dynamic> u) {
    final verified = u['isVerified'] == true;
    final activeProvider = u['isProviderActive'] == true;
    final suspended = u['isSuspended'] == true;
    final isAdmin = u['role'] == 'admin';
    final skillCount = (u['skillCount'] as num?)?.toInt() ?? 0;
    final rating = u['rating']?.toString() ?? '0.0';
    final reviewCount = u['reviewCount']?.toString() ?? '0';
    final completedJobs = u['completedJobs']?.toString() ?? '0';
    final createdAt = (u['createdAt'] ?? '').toString();
    final joined = createdAt.length >= 10 ? createdAt.substring(0, 10) : '-';

    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.person_outline),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                (u['fullName'] ?? 'User').toString(),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    Chip(label: Text('Role: ${u['role'] ?? 'user'}')),
                    if (suspended)
                      const Chip(
                        label: Text('Suspended'),
                        backgroundColor: Color(0xFFFEE2E2),
                      ),
                    if (verified)
                      const Chip(
                        label: Text('Verified Pro'),
                        backgroundColor: Color(0xFFDCFCE7),
                      ),
                    if (activeProvider)
                      const Chip(label: Text('Active in Explore')),
                  ],
                ),
                const Divider(height: 24),
                _detailLine('Phone', (u['phone'] ?? '-').toString()),
                _detailLine('Email', (u['email'] ?? '-').toString()),
                _detailLine('Sub-city', (u['subCity'] ?? '-').toString()),
                _detailLine('Skills', '$skillCount'),
                _detailLine('Rating', '$rating ($reviewCount reviews)'),
                _detailLine('Completed Jobs', completedJobs),
                _detailLine('Joined', joined),
              ],
            ),
          ),
        ),
        actions: [
          if (!isAdmin && (skillCount > 0 || verified))
            TextButton(
              onPressed: suspended
                  ? null
                  : () {
                      Navigator.of(dialogContext).pop();
                      _toggleVerify(u);
                    },
              child: Text(verified ? 'Revoke Verify' : 'Approve Pro'),
            ),
          if (!isAdmin)
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                _toggleSuspend(u);
              },
              child: Text(suspended ? 'Unban' : 'Suspend'),
            ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _detailLine(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          Expanded(child: SelectableText(value)),
        ],
      ),
    );
  }
    void _showRequestDetails(Map<String, dynamic> r) {
    final status = (r['status'] ?? '-').toString();
    final createdAt = (r['createdAt'] ?? '').toString();
    final dateStr = createdAt.length >= 10 ? createdAt.substring(0, 10) : '-';
    final preferredDate = (r['preferredDate'] ?? '').toString();
    final prefStr =
        preferredDate.length >= 10 ? preferredDate.substring(0, 10) : '-';

    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.assignment_outlined),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                (r['title'] ?? 'Service Request').toString(),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    Chip(label: Text('Status: $status')),
                    if (r['categoryName'] != null)
                      Chip(label: Text(r['categoryName'].toString())),
                    if (r['urgency'] != null)
                      Chip(label: Text('Urgency: ${r['urgency']}')),
                  ],
                ),
                const Divider(height: 24),
                _detailLine(
                  'Customer',
                  (r['customerName'] ?? r['customer']?['fullName'] ?? '-')
                      .toString(),
                ),
                if (r['customerPhone'] != null ||
                    r['customer']?['phone'] != null)
                  _detailLine(
                    'Phone',
                    (r['customerPhone'] ?? r['customer']?['phone']).toString(),
                  ),
                _detailLine(
                  'Budget',
                  'ETB ${r['budgetHintEtb'] ?? r['budget'] ?? '-'}',
                ),
                if (r['quotedPriceEtb'] != null)
                  _detailLine('Quoted Price', 'ETB ${r['quotedPriceEtb']}'),
                if (r['agreedPriceEtb'] != null)
                  _detailLine('Agreed Price', 'ETB ${r['agreedPriceEtb']}'),

                _detailLine('Sub-city', (r['subCity'] ?? '-').toString()),
                _detailLine(
                  'Address',
                  (r['addressDetails'] ?? '-').toString(),
                ),
                _detailLine('Preferred Date', prefStr),
                _detailLine('Created', dateStr),
                if ((r['description'] ?? '').toString().trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  const Text(
                    'Description',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  SelectableText(r['description'].toString()),
                ],
              ],
            ),
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
    void _showBookingDetails(Map<String, dynamic> b) {
    final status = (b['status'] ?? '-').toString();
    final scheduledRaw = (b['scheduledDate'] ?? '').toString();
    final scheduled =
        scheduledRaw.length >= 10 ? scheduledRaw.substring(0, 10) : '-';
    final createdRaw = (b['createdAt'] ?? '').toString();
    final created = createdRaw.length >= 10 ? createdRaw.substring(0, 10) : '-';

    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.work_outline),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                (b['serviceTitle'] ?? 'Booking').toString(),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    Chip(label: Text('Status: $status')),
                    if (b['categoryName'] != null)
                      Chip(label: Text(b['categoryName'].toString())),
                  ],
                ),
                const Divider(height: 24),
                _detailLine('Agreed Price', 'ETB ${b['agreedPriceEtb'] ?? '-'}'),
                _detailLine(
                  'Customer',
                  (b['customerName'] ?? b['customer']?['fullName'] ?? '-')
                      .toString(),
                ),
                if (b['customerPhone'] != null ||
                    b['customer']?['phone'] != null)
                  _detailLine(
                    'Customer Phone',
                    (b['customerPhone'] ?? b['customer']?['phone']).toString(),
                  ),
                _detailLine(
                  'Provider',
                  (b['providerName'] ?? b['provider']?['fullName'] ?? '-')
                      .toString(),
                ),
                if (b['providerPhone'] != null ||
                    b['provider']?['phone'] != null)
                  _detailLine(
                    'Provider Phone',
                    (b['providerPhone'] ?? b['provider']?['phone']).toString(),
                  ),
                _detailLine('Sub-city', (b['subCity'] ?? '-').toString()),
                _detailLine(
                  'Address',
                  (b['addressDetails'] ?? '-').toString(),
                ),
                _detailLine('Scheduled', scheduled),
                if (b['estimatedDuration'] != null)
                  _detailLine('Duration', b['estimatedDuration'].toString()),
                _detailLine('Created', created),
                if (b['customerRating'] != null)
                  _detailLine('Rating', '${b['customerRating']}/5'),
                if ((b['customerReview'] ?? '').toString().trim().isNotEmpty)
                  _detailLine('Review', b['customerReview'].toString()),
                if ((b['providerNote'] ?? '').toString().trim().isNotEmpty)
                  _detailLine('Provider Note', b['providerNote'].toString()),
              ],
            ),
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}
