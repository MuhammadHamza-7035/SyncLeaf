import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/form_template.dart';
import '../models/team_invite.dart';
import '../models/team_member.dart';
import '../providers/template_provider.dart';
import '../services/team_service.dart';
import '../theme/app_colors.dart';
import '../widgets/app_buttons.dart';
import '../widgets/app_card.dart';
import '../widgets/screen_header.dart';

class TeamScreen extends StatefulWidget {
  const TeamScreen({super.key, required this.templateId});

  final String templateId;

  @override
  State<TeamScreen> createState() => _TeamScreenState();
}

class _TeamScreenState extends State<TeamScreen> {
  final TeamService _service = TeamService();

  FormTemplate? _template;
  List<TeamMember> _members = const [];
  List<TeamInvite> _invites = const [];
  bool _loading = true;
  bool _notFound = false;
  bool _sharing = false;
  bool _creatingInvite = false;
  String? _busyMemberUid;
  String? _busyInviteCode;
  String? _error;

  bool get _isSharedLead =>
      _template != null &&
      _template!.isShared &&
      _template!.shareRole == 'lead';

  bool get _isLead =>
      _template != null &&
      (!_template!.isShared || _template!.shareRole == 'lead');

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load({bool showLoading = true}) async {
    if (showLoading && mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final template = await context.read<TemplateProvider>().getTemplate(
        widget.templateId,
      );
      if (!mounted) return;
      if (template == null) {
        setState(() {
          _template = null;
          _notFound = true;
          _loading = false;
        });
        return;
      }
      final members = template.isShared
          ? await _service.listMembers(widget.templateId)
          : <TeamMember>[];
      final invites = template.isShared
          ? await _service.listInvites(widget.templateId)
          : <TeamInvite>[];
      if (!mounted) return;
      setState(() {
        _template = template;
        _members = members;
        _invites = invites;
        _notFound = false;
        _error = null;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load team details. $error';
        _loading = false;
      });
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _shareWithTeam() async {
    if (_sharing) return;
    setState(() => _sharing = true);
    try {
      await _service.shareTemplate(widget.templateId);
      await _load(showLoading: false);
      _showMessage('Template shared with your team.');
    } on TeamServiceException catch (error) {
      _showMessage(error.message);
    } catch (error) {
      _showMessage('Could not share this template. $error');
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  Future<void> _createInvite() async {
    if (_creatingInvite) return;
    setState(() => _creatingInvite = true);
    try {
      final invite = await _service.createInvite(widget.templateId);
      await _load(showLoading: false);
      _showMessage('Invite code ${invite.code} created.');
    } on TeamServiceException catch (error) {
      _showMessage(error.message);
    } catch (error) {
      _showMessage('Could not create an invite code. $error');
    } finally {
      if (mounted) setState(() => _creatingInvite = false);
    }
  }

  Future<void> _copyCode(String code) async {
    try {
      await Clipboard.setData(ClipboardData(text: code));
      _showMessage('Invite code copied.');
    } catch (error) {
      _showMessage('Could not copy the invite code. $error');
    }
  }

  Future<void> _shareCode(TeamInvite invite) async {
    final days = invite.expiresAt == null
        ? 7
        : invite.expiresAt!.difference(DateTime.now().toUtc()).inDays;
    final validity = days <= 0
        ? 'This code expires today.'
        : 'This code expires in $days day${days == 1 ? '' : 's'}.';
    try {
      await SharePlus.instance.share(
        ShareParams(
          subject: 'SyncLeaf team invite',
          text:
              'Join my SyncLeaf team.\n\n'
              'Invite code: ${invite.code}\n\n'
              'Open SyncLeaf, choose Join a team, and enter this code. '
              '$validity',
        ),
      );
    } catch (error) {
      _showMessage('Could not share the invite code. $error');
    }
  }

  Future<void> _removeMember(TeamMember member) async {
    if (_busyMemberUid != null) return;
    final name = _memberName(member);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove member?'),
        content: Text(
          'Remove $name from this team? Their access ends, and every unused '
          'invite code for this template is deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busyMemberUid = member.memberUid);
    try {
      await _service.removeMember(widget.templateId, member.memberUid);
      await _load(showLoading: false);
      _showMessage('$name removed from the team.');
    } on TeamServiceException catch (error) {
      _showMessage(error.message);
    } catch (error) {
      _showMessage('Could not remove this member. $error');
    } finally {
      if (mounted) setState(() => _busyMemberUid = null);
    }
  }

  Future<void> _revokeInvite(TeamInvite invite) async {
    if (_busyInviteCode != null) return;
    setState(() => _busyInviteCode = invite.code);
    try {
      await _service.revokeInvite(widget.templateId, invite.code);
      await _load(showLoading: false);
      _showMessage('Invite code revoked.');
    } on TeamServiceException catch (error) {
      _showMessage(error.message);
    } catch (error) {
      _showMessage('Could not revoke this invite code. $error');
    } finally {
      if (mounted) setState(() => _busyInviteCode = null);
    }
  }

  String _memberName(TeamMember member) {
    final name = member.displayName?.trim();
    return name == null || name.isEmpty ? member.memberUid : name;
  }

  String _formatDate(DateTime? date) {
    if (date == null) return 'No expiry';
    final local = date.toLocal();
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${local.day} ${months[local.month - 1]} ${local.year}';
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    if (_notFound) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Not found')),
      );
    }
    if (_template == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _error ?? 'Could not load team details.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                OutlinedButton(onPressed: _load, child: const Text('Retry')),
              ],
            ),
          ),
        ),
      );
    }

    final template = _template!;
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
          children: [
            ScreenHeader(
              title: 'Team',
              subtitle:
                  '${template.name} · ${_members.length} '
                  'member${_members.length == 1 ? '' : 's'}',
            ),
            const SizedBox(height: 16),
            if (!_isLead)
              const AppCard(
                child: Text('Only the team lead can manage this team.'),
              )
            else ...[
              _shareCard(),
              const SizedBox(height: 12),
              _inviteCard(),
              const SizedBox(height: 12),
              _membersCard(),
              const SizedBox(height: 12),
              _invitesCard(),
            ],
          ],
        ),
      ),
    );
  }

  Widget _shareCard() {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Share with team',
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          Text(
            _isSharedLead
                ? 'This template is shared. Members can collect records for it.'
                : 'Publish this template and its versions so your team can '
                      'collect records into the same form.',
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: AppColors.muted),
          ),
          const SizedBox(height: 12),
          if (_isSharedLead)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.successBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.check_circle_outline,
                    size: 18,
                    color: AppColors.successInk,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Shared with team',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: AppColors.successInk,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else
            AppPrimaryButton(
              label: 'Share with team',
              icon: Icons.group_add_outlined,
              onPressed: _shareWithTeam,
              busy: _sharing,
            ),
        ],
      ),
    );
  }

  Widget _inviteCard() {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Invite people',
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          Text(
            _isSharedLead
                ? 'Create a single-use code that expires in seven days.'
                : 'Share this template with your team before creating invites.',
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: AppColors.muted),
          ),
          const SizedBox(height: 12),
          AppPrimaryButton(
            label: 'Create invite code',
            icon: Icons.add_link,
            onPressed: _isSharedLead ? _createInvite : null,
            busy: _creatingInvite,
          ),
        ],
      ),
    );
  }

  Widget _membersCard() {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Members',
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          if (_members.isEmpty)
            Text(
              'No members yet. Share an invite code to add your team.',
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: AppColors.muted),
            )
          else
            for (var index = 0; index < _members.length; index++) ...[
              if (index > 0) const Divider(height: 20, color: AppColors.line),
              _memberRow(_members[index]),
            ],
        ],
      ),
    );
  }

  Widget _memberRow(TeamMember member) {
    final isLead = member.role == 'lead';
    final busy = _busyMemberUid == member.memberUid;
    return Row(
      children: [
        CircleAvatar(
          radius: 18,
          backgroundColor: AppColors.tealSoft,
          child: Text(
            _initial(_memberName(member)),
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: AppColors.tealDark,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _memberName(member),
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 2),
              Text(
                isLead ? 'Lead' : 'Member',
                style: Theme.of(context).textTheme.labelSmall
                    ?.copyWith(color: AppColors.muted),
              ),
            ],
          ),
        ),
        if (!isLead)
          TextButton(
            onPressed: busy ? null : () => _removeMember(member),
            style: TextButton.styleFrom(
              foregroundColor: AppColors.error,
              minimumSize: const Size(64, 48),
            ),
            child: busy
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Remove'),
          ),
      ],
    );
  }

  Widget _invitesCard() {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Unused invite codes',
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          if (_invites.isEmpty)
            Text(
              'No unused invite codes.',
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: AppColors.muted),
            )
          else
            for (var index = 0; index < _invites.length; index++) ...[
              if (index > 0) const Divider(height: 20, color: AppColors.line),
              _inviteRow(_invites[index]),
            ],
        ],
      ),
    );
  }

  Widget _inviteRow(TeamInvite invite) {
    final busy = _busyInviteCode == invite.code;
    final expired =
        invite.expiresAt != null &&
        !invite.expiresAt!.toLocal().isAfter(DateTime.now());
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            color: AppColors.tealSoft,
            borderRadius: BorderRadius.circular(12),
          ),
          child: SelectableText(
            invite.code,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: AppColors.tealDark,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.2,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          expired
              ? 'Expired ${_formatDate(invite.expiresAt)}'
              : 'Expires ${_formatDate(invite.expiresAt)}',
          style: Theme.of(context).textTheme.labelSmall
              ?.copyWith(color: expired ? AppColors.error : AppColors.muted),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 4,
          runSpacing: 4,
          children: [
            TextButton.icon(
              onPressed: busy ? null : () => _copyCode(invite.code),
              icon: const Icon(Icons.copy_outlined, size: 17),
              label: const Text('Copy'),
              style: TextButton.styleFrom(
                minimumSize: const Size(72, 48),
                foregroundColor: AppColors.tealDark,
              ),
            ),
            TextButton.icon(
              onPressed: busy ? null : () => _shareCode(invite),
              icon: const Icon(Icons.share_outlined, size: 17),
              label: const Text('Share'),
              style: TextButton.styleFrom(
                minimumSize: const Size(72, 48),
                foregroundColor: AppColors.tealDark,
              ),
            ),
            TextButton.icon(
              onPressed: busy ? null : () => _revokeInvite(invite),
              icon: busy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.delete_outline, size: 17),
              label: const Text('Revoke'),
              style: TextButton.styleFrom(
                minimumSize: const Size(84, 48),
                foregroundColor: AppColors.error,
              ),
            ),
          ],
        ),
      ],
    );
  }

  String _initial(String name) {
    final trimmed = name.trim();
    return trimmed.isEmpty ? '?' : trimmed.characters.first.toUpperCase();
  }
}
