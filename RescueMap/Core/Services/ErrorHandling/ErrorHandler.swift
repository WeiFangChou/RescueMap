//
//  ErrorHandler.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/10/1.
//
//  統一的錯誤處理和恢復機制

import Foundation
import Combine

// MARK: - Error Handler Protocol
protocol ErrorHandlerProtocol {
    func handle(_ error: NetworkError) -> ErrorRecoveryStrategy
    func recover(from error: NetworkError, using strategy: ErrorRecoveryStrategy) -> AnyPublisher<Void, Never>
    func shouldRetry(for error: NetworkError, attempt: Int) -> Bool
}

// MARK: - Error Recovery Strategy
enum ErrorRecoveryStrategy {
    case none
    case retry(maxAttempts: Int, delay: TimeInterval)
    case exponentialBackoff(baseDelay: TimeInterval, maxAttempts: Int)
    case fallbackToCache
    case refreshTokenAndRetry
    case showAlert(title: String, message: String)
    case custom(handler: () -> Void)
}

// MARK: - Retry Policy
struct RetryPolicy {
    let maxAttempts: Int
    let delay: TimeInterval
    let backoffMultiplier: Double
    let shouldRetry: (NetworkError) -> Bool

    static let `default` = RetryPolicy(
        maxAttempts: 3,
        delay: 1.0,
        backoffMultiplier: 2.0,
        shouldRetry: { error in
            switch error {
            case .timeout, .noConnection, .serverError:
                return true
            default:
                return false
            }
        }
    )

    static let aggressive = RetryPolicy(
        maxAttempts: 5,
        delay: 0.5,
        backoffMultiplier: 1.5,
        shouldRetry: { _ in true }
    )

    static let conservative = RetryPolicy(
        maxAttempts: 2,
        delay: 2.0,
        backoffMultiplier: 3.0,
        shouldRetry: { error in
            if case .serverError = error {
                return true
            }
            return false
        }
    )
}

// MARK: - Error Handler Implementation
final class ErrorHandler: ErrorHandlerProtocol {
    static let shared = ErrorHandler()

    private let retryPolicy: RetryPolicy

    init(retryPolicy: RetryPolicy = .default) {
        self.retryPolicy = retryPolicy
    }

    func handle(_ error: NetworkError) -> ErrorRecoveryStrategy {
        switch error {
        case .noConnection, .timeout:
            return .exponentialBackoff(baseDelay: 1.0, maxAttempts: 3)

        case .unauthorized:
            return .refreshTokenAndRetry

        case .serverError:
            return .retry(maxAttempts: 2, delay: 2.0)

        case .invalidData, .decodingError:
            return .fallbackToCache

        case .rateLimitExceeded:
            return .exponentialBackoff(baseDelay: 5.0, maxAttempts: 1)

        case .validationError(let message):
            return .showAlert(title: "驗證錯誤", message: message)

        case .forbidden, .notFound:
            return .showAlert(title: "錯誤", message: error.localizedDescription)

        default:
            return .none
        }
    }

    func recover(from error: NetworkError, using strategy: ErrorRecoveryStrategy) -> AnyPublisher<Void, Never> {
        switch strategy {
        case .none:
            return Just(()).eraseToAnyPublisher()

        case .retry(let maxAttempts, let delay):
            return Timer.publish(every: delay, on: .main, in: .common)
                .autoconnect()
                .prefix(maxAttempts)
                .map { _ in () }
                .eraseToAnyPublisher()

        case .exponentialBackoff(let baseDelay, let maxAttempts):
            return Publishers.Sequence(
                sequence: (0..<maxAttempts).map { attempt in
                    baseDelay * pow(retryPolicy.backoffMultiplier, Double(attempt))
                }
            )
            .flatMap { delay in
                Just(())
                    .delay(for: .seconds(delay), scheduler: DispatchQueue.main)
            }
            .eraseToAnyPublisher()

        case .fallbackToCache:
            // Trigger cache loading
            return Just(()).eraseToAnyPublisher()

        case .refreshTokenAndRetry:
            // Refresh authentication token
            return refreshAuthToken()

        case .showAlert(let title, let message):
            showErrorAlert(title: title, message: message)
            return Just(()).eraseToAnyPublisher()

        case .custom(let handler):
            handler()
            return Just(()).eraseToAnyPublisher()
        }
    }

    func shouldRetry(for error: NetworkError, attempt: Int) -> Bool {
        guard attempt < retryPolicy.maxAttempts else { return false }
        return retryPolicy.shouldRetry(error)
    }

    // MARK: - Private Methods

    private func refreshAuthToken() -> AnyPublisher<Void, Never> {
        // Implement token refresh logic
        return DeviceManager.shared.registerDevice()
            .map { _ in () }
            .replaceError(with: ())
            .eraseToAnyPublisher()
    }

    private func showErrorAlert(title: String, message: String) {
        DispatchQueue.main.async {
            // This would typically trigger a UI alert
            debugPrint("⚠️ Error Alert: \(title) - \(message)")
        }
    }
}

// MARK: - Combine Extensions for Error Handling
extension Publisher where Failure == NetworkError {
    /// 自動重試與錯誤恢復
    func withErrorHandling(
        errorHandler: ErrorHandler = .shared,
        retryPolicy: RetryPolicy = .default
    ) -> AnyPublisher<Output, Failure> {
        self.tryCatch { error -> AnyPublisher<Output, Failure> in
            let strategy = errorHandler.handle(error)

            switch strategy {
            case .retry(let maxAttempts, let delay):
                return self.retry(maxAttempts, delay: delay)

            case .exponentialBackoff(let baseDelay, let maxAttempts):
                return self.retryWithExponentialBackoff(
                    maxAttempts: maxAttempts,
                    baseDelay: baseDelay
                )

            default:
                return errorHandler.recover(from: error, using: strategy)
                    .flatMap { _ in
                        Fail<Output, Failure>(error: error)
                    }
                    .eraseToAnyPublisher()
            }
        }
        .mapError { $0 as? NetworkError ?? .unknown($0) }
        .eraseToAnyPublisher()
    }

    /// 重試機制
    func retry(_ times: Int, delay: TimeInterval) -> AnyPublisher<Output, Failure> {
        self.catch { error -> AnyPublisher<Output, Failure> in
            if times > 0 {
                return Just(())
                    .delay(for: .seconds(delay), scheduler: DispatchQueue.main)
                    .flatMap { _ in
                        self.retry(times - 1, delay: delay)
                    }
                    .eraseToAnyPublisher()
            } else {
                return Fail(error: error).eraseToAnyPublisher()
            }
        }
        .eraseToAnyPublisher()
    }

    /// 指數退避重試
    func retryWithExponentialBackoff(
        maxAttempts: Int,
        baseDelay: TimeInterval,
        multiplier: Double = 2.0
    ) -> AnyPublisher<Output, Failure> {
        var attempt = 0

        return self.catch { error -> AnyPublisher<Output, Failure> in
            attempt += 1
            if attempt < maxAttempts {
                let delay = baseDelay * pow(multiplier, Double(attempt - 1))
                return Just(())
                    .delay(for: .seconds(delay), scheduler: DispatchQueue.main)
                    .flatMap { _ in
                        self.retryWithExponentialBackoff(
                            maxAttempts: maxAttempts,
                            baseDelay: baseDelay,
                            multiplier: multiplier
                        )
                    }
                    .eraseToAnyPublisher()
            } else {
                return Fail(error: error).eraseToAnyPublisher()
            }
        }
        .eraseToAnyPublisher()
    }
}

// MARK: - Error Logging
final class ErrorLogger {
    static let shared = ErrorLogger()

    private let logQueue = DispatchQueue(label: "com.rescuemap.errorlog", qos: .utility)
    private var errorLog: [ErrorLogEntry] = []

    struct ErrorLogEntry {
        let timestamp: Date
        let error: NetworkError
        let context: String?
        let stackTrace: [String]?
    }

    func log(_ error: NetworkError, context: String? = nil) {
        logQueue.async { [weak self] in
            let entry = ErrorLogEntry(
                timestamp: Date(),
                error: error,
                context: context,
                stackTrace: Thread.callStackSymbols
            )
            self?.errorLog.append(entry)
            self?.persistLog(entry)
        }
    }

    private func persistLog(_ entry: ErrorLogEntry) {
        #if DEBUG
        print("🔴 Error Log:")
        print("  Time: \(entry.timestamp)")
        print("  Error: \(entry.error)")
        if let context = entry.context {
            print("  Context: \(context)")
        }
        #endif
    }

    func getRecentErrors(count: Int = 10) -> [ErrorLogEntry] {
        return Array(errorLog.suffix(count))
    }

    func clearLogs() {
        logQueue.async { [weak self] in
            self?.errorLog.removeAll()
        }
    }
}