// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'secret_clipboard.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(secretClipboard)
final secretClipboardProvider = SecretClipboardProvider._();

final class SecretClipboardProvider
    extends
        $FunctionalProvider<SecretClipboard, SecretClipboard, SecretClipboard>
    with $Provider<SecretClipboard> {
  SecretClipboardProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'secretClipboardProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$secretClipboardHash();

  @$internal
  @override
  $ProviderElement<SecretClipboard> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  SecretClipboard create(Ref ref) {
    return secretClipboard(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(SecretClipboard value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<SecretClipboard>(value),
    );
  }
}

String _$secretClipboardHash() => r'ee13d06a09ec9386cd25ce7a6cc8863517774aa6';
