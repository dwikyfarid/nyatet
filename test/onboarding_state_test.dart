import 'package:flutter_test/flutter_test.dart';
import 'package:nyatet/domain/onboarding/onboarding_step.dart';

void main() {
  test('urutan tol: langkah pertama yang belum beres', () {
    expect(nextStep(const OnboardingStatus(done: {})), OnboardingStep.signIn);
    expect(nextStep(const OnboardingStatus(done: {OnboardingStep.signIn})),
        OnboardingStep.family);
    expect(nextStep(OnboardingStatus(done: OnboardingStep.values.toSet())),
        isNull);
  });

  test('setup kantong setelah keluarga, sebelum izin notifikasi', () {
    expect(
        nextStep(const OnboardingStatus(
            done: {OnboardingStep.signIn, OnboardingStep.family})),
        OnboardingStep.householdSetup);
  });

  test('izin ditolak = boleh lanjut, catat otomatis mati', () {
    const s = OnboardingStatus(done: {
      OnboardingStep.signIn,
      OnboardingStep.family,
      OnboardingStep.householdSetup
    }, notificationDeclined: true);
    expect(nextStep(s), OnboardingStep.tutorial);
    expect(autoCaptureOff(s), isTrue);
  });

  test('lubang di tengah tetap diisi berurutan', () {
    // tutorial sudah, izin dicabut, belum pernah ditolak
    const s = OnboardingStatus(done: {
      OnboardingStep.signIn,
      OnboardingStep.family,
      OnboardingStep.householdSetup,
      OnboardingStep.tutorial,
    });
    expect(nextStep(s), OnboardingStep.notificationAccess);
    expect(
        autoCaptureOff(OnboardingStatus(done: OnboardingStep.values.toSet())),
        isFalse);
  });

  test('nomor langkah', () {
    expect(stepNumber(OnboardingStep.signIn), 1);
    expect(stepNumber(OnboardingStep.householdSetup), 3);
    expect(stepNumber(OnboardingStep.tutorial), 5);
    expect(kStepCount, 5);
  });
}
