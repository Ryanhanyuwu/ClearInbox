import IdentityLookup

final class MessageFilterExtension: ILMessageFilterExtension, ILMessageFilterQueryHandling {
    func handle(_ queryRequest: ILMessageFilterQueryRequest,
                context: ILMessageFilterExtensionContext,
                completion: @escaping (ILMessageFilterQueryResponse) -> Void) {
        let result = Filter.check(queryRequest.sender ?? "", queryRequest.messageBody ?? "", Policy.read())
        let response = ILMessageFilterQueryResponse()
        response.action = result.junk ? .junk : .allow
        completion(response)
    }
}
