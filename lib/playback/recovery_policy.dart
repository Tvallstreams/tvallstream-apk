class RecoveryPolicy {
  static const openingTimeout = Duration(seconds: 25);
  static const watchdogInterval = Duration(seconds: 1);
  static const stallTimeout = Duration(seconds: 20);
  static const stablePeriod = Duration(seconds: 60);

  static const retryDelays = <Duration>[
    Duration(seconds: 1),
    Duration(seconds: 3),
    Duration(seconds: 5),
  ];

  static int get maxAttempts => retryDelays.length;
}