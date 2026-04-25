import Foundation

enum LoadingState<T> {
    case idle
    case loading
    case loaded(T)
    case failed(Error)
    
    var isLoading: Bool {
        if case .loading = self { return true }
        return false
    }
    
    var value: T? {
        if case .loaded(let val) = self { return val }
        return nil
    }
    
    var error: Error? {
        if case .failed(let err) = self { return err }
        return nil
    }
    
    var isIdle: Bool {
        if case .idle = self { return true }
        return false
    }
}
