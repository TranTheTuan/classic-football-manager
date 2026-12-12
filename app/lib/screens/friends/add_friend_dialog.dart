import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../online/friend_code.dart';
import '../../online/friends_api.dart';
import '../../online/online_scope.dart';
import '../../theme/app_theme.dart';
import '../../theme/tokens.dart';
import '../../ui/app_dialog.dart';
import '../../ui/primary_button.dart';
import 'friends_error_text.dart';

/// Asks for a friend code and looks the player up. Pops with what it found and the normalised code
/// when the player can still be asked or asked back; otherwise it explains why not.
class AddFriendDialog extends StatefulWidget {
  const AddFriendDialog({super.key});

  @override
  State<AddFriendDialog> createState() => _AddFriendDialogState();
}

class _AddFriendDialogState extends State<AddFriendDialog> {
  final input = TextEditingController();
  String? error;
  bool busy = false;

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data?.text != null) setState(() => input.text = data!.text!);
  }

  Future<void> _send() async {
    final code = normaliseFriendCode(input.text);
    if (code.isEmpty) return setState(() => error = 'Enter a friend code.');
    setState(() {
      busy = true;
      error = null;
    });
    String? problem;
    LookupResult? found;
    try {
      found = await OnlineScope.of(context).lookup(code);
      problem = switch (found.relation) {
        Relation.friend => friendsErrorText(FriendsError.alreadyFriends),
        Relation.sent => 'You already sent a request to this player.',
        _ => null,
      };
    } on FriendsFailure catch (e) {
      problem = friendsErrorText(e.error);
    }
    if (!mounted) return;
    if (problem == null) return Navigator.of(context).pop((found!, code));
    setState(() {
      busy = false;
      error = problem;
    });
  }

  @override
  Widget build(BuildContext context) => AppDialog(
        title: 'Add friend',
        content: SizedBox(
          width: 360,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Enter a valid friend code to send a request.', style: AppText.onDarkMuted, textAlign: TextAlign.center),
            const SizedBox(height: T.spaceMd),
            Row(children: [
              Expanded(
                child: TextField(
                  controller: input,
                  autofocus: true,
                  textCapitalization: TextCapitalization.characters,
                  textAlign: TextAlign.center,
                  maxLength: 14,
                  style: AppText.onDark,
                  cursorColor: T.accentNeon,
                  onSubmitted: (_) => busy ? null : _send(),
                  decoration: InputDecoration(
                    isDense: true,
                    counterText: '',
                    hintText: 'Enter code',
                    hintStyle: AppText.onDarkMuted,
                    filled: true,
                    fillColor: T.panelHeaderRaised,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(T.radiusSm), borderSide: BorderSide.none),
                    focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(T.radiusSm), borderSide: const BorderSide(color: T.accentNeon)),
                  ),
                ),
              ),
              const SizedBox(width: T.spaceSm),
              Semantics(
                button: true,
                label: 'Paste code',
                child: GestureDetector(
                  onTap: _paste,
                  child: Container(
                      width: 40, height: 40, alignment: Alignment.center, decoration: charcoalDecoration(raised: true),
                      child: const Icon(Icons.content_paste_rounded, size: 22, color: T.inkOnDark)),
                ),
              ),
            ]),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: T.spaceSm),
                child: Text(error!, textAlign: TextAlign.center, style: AppText.onDarkMuted.copyWith(color: T.resultLoss)),
              ),
          ]),
        ),
        actions: [
          AppButton.secondary('Cancel', expand: false, compact: true, onPressed: () => Navigator.of(context).pop()),
          AppButton.primary('Send', expand: false, compact: true, onPressed: busy ? null : _send),
        ],
      );
}
