global with sharing class FlowManagerMCP {

    // INPUT PARAMETERS
    global class FlowRequest {

        @InvocableVariable(
            label='Method Name'
            description='Operation to perform: get, create, or update.'
            required=true
        )
        global String methodName;

        @InvocableVariable(
            label='Flow Name'
            description='API name of the Salesforce Flow.'
            required=true
        )
        global String flowName;

        @InvocableVariable(
            label='Flow Definition'
            description='Flow Metadata as JSON. Required for create and update.'
        )
        global String flowDefinition;
    }

    // OUTPUT PARAMETERS
    global class FlowResponse {

        @InvocableVariable(
            label='Success'
            description='Whether the operation succeeded.'
        )
        global Boolean success;

        @InvocableVariable(
            label='Message'
            description='Operation result or error message.'
        )
        global String message;

        @InvocableVariable(
            label='Flow Definition'
            description='Retrieved Flow metadata as JSON.'
        )
        global String flowDefinition;

        @InvocableVariable(
            label='Flow ID'
            description='Salesforce Flow version ID.'
        )
        global String flowId;
    }

    // MCP ENTRY POINT
    @InvocableMethod(
        label='Manage Salesforce Flow'
        description='Get, create, or update Salesforce Flow metadata.'
        callout=true
    )
    global static List<FlowResponse> execute(
        List<FlowRequest> requests
    ) {

        List<FlowResponse> responses = new List<FlowResponse>();

        for (FlowRequest req : requests) {

            FlowResponse res = new FlowResponse();

            try {

                Map<String, Object> out = FlowManager.execute(
                    req.methodName,
                    req.flowName,
                    req.flowDefinition
                );

                res.success = (Boolean) out.get('success');
                res.message = (String) out.get('message');

                Map<String, Object> data =
                    (Map<String, Object>) out.get('data');

                if (data != null) {
                    // get returns 'Id', create returns 'id'.
                    // Apex map keys are case-sensitive.
                    res.flowId = data.containsKey('Id')
                        ? (String) data.get('Id')
                        : (String) data.get('id');

                    // Only get returns Metadata. It can be edited
                    // and passed straight back to update.
                    if (data.containsKey('Metadata')) {
                        res.flowDefinition =
                            JSON.serialize(data.get('Metadata'));
                        res.message +=
                            ' Version ' + data.get('VersionNumber') +
                            ', status ' + data.get('Status') + '.';
                    }
                }

            } catch (Exception e) {

                res.success = false;
                res.message = e.getMessage();
            }

            responses.add(res);
        }

        return responses;
    }
}
