public with sharing class FlowManager {

    private static final String API_VERSION = 'v65.0';
    private static final String BASE_URL =
        'callout:Salesforce_Tooling/services/data/' +
        API_VERSION + '/tooling';

    /**
     * Main entry point.
     *
     * methodName: get | create | update
     * flowName: Flow API Name
     * flowDefinition: JSON representation of Flow Metadata
     */
    public static Map<String, Object> execute(
        String methodName,
        String flowName,
        String flowDefinition
    ) {
        try {
            if (String.isBlank(methodName) ||
                String.isBlank(flowName)) {
                throw new FlowManagerException(
                    'Method name and Flow name are required.'
                );
            }

            methodName = methodName.trim().toLowerCase();

            if (methodName == 'get') {
                return getFlow(flowName);
            }

            if (methodName == 'create') {
                return createFlow(flowName, flowDefinition);
            }

            if (methodName == 'update') {
                return updateFlow(flowName, flowDefinition);
            }

            throw new FlowManagerException(
                'Invalid method. Use get, create or update.'
            );

        } catch (Exception e) {
            return result(false, e.getMessage(), null);
        }
    }

    // -----------------------------------------
    // GET FLOW (latest version)
    // -----------------------------------------

    private static Map<String, Object> getFlow(
        String flowName
    ) {
        String soql =
            'SELECT Id, FullName, Metadata, Status, VersionNumber ' +
            'FROM Flow ' +
            'WHERE Definition.DeveloperName = \'' +
            String.escapeSingleQuotes(flowName) + '\' ' +
            'ORDER BY VersionNumber DESC LIMIT 1';

        String endpoint = BASE_URL +
            '/query/?q=' +
            EncodingUtil.urlEncode(soql, 'UTF-8');

        HttpResponse response = sendRequest('GET', endpoint, null);

        Map<String, Object> responseData =
            (Map<String, Object>) JSON.deserializeUntyped(
                response.getBody()
            );

        List<Object> records =
            (List<Object>) responseData.get('records');

        if (records == null || records.isEmpty()) {
            return result(false, 'Flow not found: ' + flowName, null);
        }

        return result(
            true,
            'Flow retrieved successfully.',
            (Map<String, Object>) records[0]
        );
    }

    // -----------------------------------------
    // CREATE FLOW
    // -----------------------------------------

    private static Map<String, Object> createFlow(
        String flowName,
        String flowDefinition
    ) {
        if (String.isBlank(flowDefinition)) {
            throw new FlowManagerException(
                'Flow definition is required for create.'
            );
        }

        // Check whether the Flow already exists.
        Map<String, Object> existing = getFlow(flowName);

        if ((Boolean) existing.get('success')) {
            throw new FlowManagerException(
                'Flow already exists: ' + flowName
            );
        }

        Map<String, Object> requestBody = new Map<String, Object>{
            'FullName' => flowName,
            'Metadata' => JSON.deserializeUntyped(flowDefinition)
        };

        HttpResponse response = sendRequest(
            'POST',
            BASE_URL + '/sobjects/Flow/',
            JSON.serialize(requestBody)
        );

        return result(
            true,
            'Flow created successfully.',
            JSON.deserializeUntyped(response.getBody())
        );
    }

    // -----------------------------------------
    // UPDATE FLOW
    // -----------------------------------------

    private static Map<String, Object> updateFlow(
        String flowName,
        String flowDefinition
    ) {
        if (String.isBlank(flowDefinition)) {
            throw new FlowManagerException(
                'Flow definition is required for update.'
            );
        }

        Map<String, Object> existing = getFlow(flowName);

        if (!(Boolean) existing.get('success')) {
            throw new FlowManagerException(
                'Cannot update. Flow does not exist: ' + flowName
            );
        }

        Map<String, Object> flowRecord =
            (Map<String, Object>) existing.get('data');

        // ===== ADD THIS BLOCK =====
        // Only a Draft can be overwritten, so otherwise add a new version.
        if ((String) flowRecord.get('Status') != 'Draft') {
            Map<String, Object> newVersion = new Map<String, Object>{
                'FullName' => flowName + '-' +
    (Integer.valueOf(String.valueOf(flowRecord.get('VersionNumber'))) + 1),
                'Metadata' => JSON.deserializeUntyped(flowDefinition)
            };

            HttpResponse created = sendRequest(
                'POST',
                BASE_URL + '/sobjects/Flow/',
                JSON.serialize(newVersion)
            );

            return result(
                true,
                'New flow version created.',
                JSON.deserializeUntyped(created.getBody())
            );
        }
        // ===== END OF NEW BLOCK =====
        String flowId = (String) flowRecord.get('Id');

        Map<String, Object> requestBody = new Map<String, Object>{
            'Metadata' => JSON.deserializeUntyped(flowDefinition)
        };

        // Apex does not support PATCH, so POST with a method override.
        HttpResponse response = sendRequest(
            'POST',
            BASE_URL + '/sobjects/Flow/' + flowId + '?_HttpMethod=PATCH',
            JSON.serialize(requestBody)
        );

        return result(
            true,
            'Flow updated successfully.',
            new Map<String, Object>{
                'id' => flowId,
                'statusCode' => response.getStatusCode()
            }
        );
    }

    // -----------------------------------------
    // HTTP CALLOUT
    // -----------------------------------------

    private static HttpResponse sendRequest(
        String method,
        String endpoint,
        String requestBody
    ) {
        HttpRequest request = new HttpRequest();

        request.setEndpoint(endpoint);
        request.setMethod(method);
        request.setHeader('Content-Type', 'application/json');
        request.setTimeout(120000);

        if (requestBody != null) {
            request.setBody(requestBody);
        }

        HttpResponse response = new Http().send(request);

        Integer statusCode = response.getStatusCode();

        if (statusCode < 200 || statusCode >= 300) {
            throw new FlowManagerException(
                'Salesforce API Error (' + statusCode +
                '): ' + response.getBody()
            );
        }

        return response;
    }

    // -----------------------------------------
    // RESPONSE
    // -----------------------------------------

    private static Map<String, Object> result(
        Boolean success,
        String message,
        Object data
    ) {
        return new Map<String, Object>{
            'success' => success,
            'message' => message,
            'data' => data
        };
    }

    public class FlowManagerException extends Exception {}
}
