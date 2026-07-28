/// Public destinations configured for the first Patram release.
abstract final class PatramContact {
  /// Public policy location to publish before the production rollout.
  static final privacyPolicyUri = Uri.https('patram.app', '/privacy');

  /// Support mailbox to verify before the production rollout.
  static final supportEmailUri = Uri(
    scheme: 'mailto',
    path: 'support@patram.app',
    queryParameters: {
      'subject': 'Patram support request',
      'body':
          'App version:\nAndroid version:\n\nDescribe the problem without attaching document images or sensitive text:\n',
    },
  );
}
