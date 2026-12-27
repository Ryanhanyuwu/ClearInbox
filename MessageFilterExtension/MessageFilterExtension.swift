import IdentityLookup

final class MessageFilterExtension: ILMessageFilterExtension, ILMessageFilterQueryHandling {
    func handle(_ queryRequest: ILMessageFilterQueryRequest,
                context: ILMessageFilterExtensionContext,
                completion: @escaping (ILMessageFilterQueryResponse) -> Void) {
        completion(AppleMessagesAdapter.response(sender: queryRequest.sender,
                                           body: queryRequest.messageBody,
                                           policy: Policy.read()))
    }
}
