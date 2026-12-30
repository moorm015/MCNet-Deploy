-- MCNet tower link-state routing database
-- Version 0.8.0

local module = {}

local function now()
    return os.clock()
end

local function countMap(value)
    local count = 0

    for _ in pairs(value or {}) do
        count = count + 1
    end

    return count
end

local function sortedValues(map, field)
    local result = {}

    for _, value in pairs(map or {}) do
        table.insert(result, value)
    end

    table.sort(result, function(left, right)
        return tostring(left[field] or left.address or "") < tostring(right[field] or right.address or "")
    end)

    return result
end

local function addEdge(graph, left, right)
    if not left or not right or left == "" or right == "" or left == right then
        return
    end

    graph[left] = graph[left] or {}
    graph[right] = graph[right] or {}
    graph[left][right] = true
    graph[right][left] = true
end

function module.new(selfAddress, config)
    local routing = {}
    local address = tostring(selfAddress or "UNKNOWN")
    local neighbours = {}
    local localEndpoints = {}
    local lsdb = {}
    local cache, localRevision, builds = nil, 0, 0
    local function changed()
        localRevision = localRevision + 1
        cache = nil
    end
    function routing.revision() return localRevision end
    function routing.builds() return builds end

    local function fresh(record, timeout)
        local timestamp =
            record
            and (
                record.lastSeen
                or record.receivedAt
            )

        return timestamp
            and now() - timestamp <= timeout
    end

    function routing.setAddress(newAddress)
        address = tostring(newAddress or "UNKNOWN")
        neighbours = {}
        localEndpoints = {}
        lsdb = {}
        changed()
    end

    function routing.updateNeighbour(neighbourAddress, distance, metadata)
        neighbourAddress = tostring(neighbourAddress or "")

        if neighbourAddress == "" or neighbourAddress == address then
            return false
        end

        if not neighbours[neighbourAddress] or (metadata and metadata.bootId ~= neighbours[neighbourAddress].bootId) then changed() end
        local record = neighbours[neighbourAddress] or {
            address = neighbourAddress
        }

        record.distance = tonumber(distance) or record.distance or 0
        record.lastSeen = now()
        record.region = metadata and metadata.region or record.region
        record.friendlyName = metadata and metadata.friendlyName or record.friendlyName
        record.bootId = metadata and metadata.bootId
        neighbours[neighbourAddress] = record
        return true
    end

    function routing.registerEndpoint(endpointAddress, distance, metadata)
        endpointAddress = tostring(endpointAddress or "")

        if endpointAddress == "" or endpointAddress == address then
            return false
        end

        local record = localEndpoints[endpointAddress] or {
            address = endpointAddress
        }

        record.distance = tonumber(distance) or record.distance or 0
        record.lastSeen = now()
        record.type = metadata and metadata.type or record.type
        record.region = metadata and metadata.region or record.region
        record.friendlyName = metadata and metadata.friendlyName or record.friendlyName
        record.systemName = metadata and metadata.systemName or record.systemName
        if not localEndpoints[endpointAddress] or record.session ~= (metadata and metadata.session)
            or record.generation ~= (metadata and metadata.generation) then changed() end
        record.session = metadata and metadata.session
        record.generation = metadata and metadata.generation
        localEndpoints[endpointAddress] = record
        return true
    end

    function routing.createLSA(bootId, sequence, device)
        local neighbourList = {}
        local endpointList = {}

        for neighbourAddress, record in pairs(neighbours) do
            if fresh(record, config.neighbourTimeout) then
                table.insert(neighbourList, neighbourAddress)
            end
        end

        table.sort(neighbourList)

        for endpointAddress, record in pairs(localEndpoints) do
            if fresh(record, config.endpointTimeout) then
                table.insert(endpointList, {
                    address = endpointAddress,
                    type = record.type, session = record.session,
                    generation = record.generation
                })
            end
        end

        table.sort(endpointList, function(left, right)
            return tostring(left.address) < tostring(right.address)
        end)

        return {
            origin = address,
            bootId = tostring(bootId or ""),
            sequence = tonumber(sequence) or 0,
            generated = now(),
            region = device and device.region or "UNKNOWN",
            friendlyName = device and device.friendlyName or "",
            neighbours = neighbourList,
            endpoints = endpointList
        }
    end

    function routing.acceptLSA(payload)
        if type(payload) ~= "table" then
            return false, "LSA payload is invalid"
        end

        local origin = tostring(payload.origin or "")

        if origin == "" or origin == address then
            return false, "LSA origin is invalid"
        end

        local bootId = tostring(payload.bootId or "")
        local sequence = tonumber(payload.sequence)

        if bootId == "" or not sequence then
            return false, "LSA identity is incomplete"
        end

        local current = lsdb[origin]

        if current
            and current.bootId == bootId
            and sequence <= current.sequence then
            return false, "LSA is not newer"
        end

        if current and current.previousBoot==bootId then return false,"Retired session" end
        local links, endpoints = payload.neighbours or {}, payload.endpoints or {}
        if type(links) ~= "table" or type(endpoints) ~= "table" or #links>512 or #endpoints>512 then return false end
        local signature = {bootId}
        local linked = {}
        for _,n in ipairs(links) do
            if type(n)~="string" then return false end
            linked[n]=true
            signature[#signature+1]=n
        end
        for _,e in ipairs(endpoints) do
            if type(e)~="table" or type(e.address)~="string" or
                (e.generation and type(e.generation)~="number") then return false end
            signature[#signature+1]=e.address..":"..tostring(e.session)..":"..tostring(e.generation)
        end
        local key = table.concat(signature,"|")
        if not current or key~=current.key then cache=nil end
        for _,e in ipairs(endpoints) do
            local old = localEndpoints[e.address]
            if old and e.session and old.session==e.session and (e.generation or 0)>(old.generation or 0) then
                localEndpoints[e.address]=nil
                changed()
            end
        end
        lsdb[origin] = {
            key=key, linked=linked,
            previousBoot=current and (current.bootId~=bootId and current.bootId or current.previousBoot),
            origin = origin,
            bootId = bootId,
            sequence = sequence,
            receivedAt = now(),
            region = payload.region,
            friendlyName = payload.friendlyName,
            neighbours = payload.neighbours or {},
            endpoints = payload.endpoints or {}
        }

        return true
    end

    function routing.prune()
        local currentTime = now()

        local function collectExpired(map, timestampField, timeout)
            local expiredKeys = {}

            for key, record in pairs(map) do
                local timestamp = type(record) == "table"
                    and record[timestampField]
                    or 0

                if currentTime - (tonumber(timestamp) or 0) > timeout then
                    expiredKeys[#expiredKeys + 1] = key
                end
            end

            return expiredKeys
        end

        local expiredNeighbours = collectExpired(
            neighbours,
            "lastSeen",
            config.neighbourTimeout
        )
        local expiredEndpoints = collectExpired(
            localEndpoints,
            "lastSeen",
            config.endpointTimeout
        )
        local expiredTopology = collectExpired(
            lsdb,
            "receivedAt",
            config.topologyTimeout
        )

        if #expiredNeighbours+#expiredEndpoints>0 then changed() end
        if #expiredTopology>0 then cache=nil end
        for _, key in ipairs(expiredNeighbours) do
            neighbours[key] = nil
        end

        for _, key in ipairs(expiredEndpoints) do
            localEndpoints[key] = nil
        end

        for _, key in ipairs(expiredTopology) do
            lsdb[key] = nil
        end
    end

    function routing.isLocalEndpoint(destination)
        local record = localEndpoints[destination]
        return fresh(record, config.endpointTimeout) == true
    end

    -- Only use a directly heard first hop. A remote withdrawal overrides a stale reverse link.
    local function routes()
        if cache then return cache end
        builds = builds + 1
        local graph, owners, claims = {}, {}, {}
        for n in pairs(neighbours) do addEdge(graph,address,n) end
        for origin,record in pairs(lsdb) do
            for _,n in ipairs(record.neighbours) do
                if n~=address and lsdb[n] and lsdb[n].linked[origin] then addEdge(graph,origin,n) end
            end
        end
        local queue, first, head = {address}, {[address]=address}, 1
        while head<=#queue do
            local u=queue[head]
            head=head+1
            for n in pairs(graph[u] or {}) do
                if not first[n] then
                    first[n]=u==address and n or first[u]
                    queue[#queue+1]=n
                end
            end
        end
        for origin,record in pairs(lsdb) do
            if first[origin] then
                for _,e in ipairs(record.endpoints) do
                    local old=claims[e.address]
                    if not old or (old.session==e.session and (e.generation or 0)>(old.generation or 0))
                        or (old.session~=e.session and record.receivedAt>lsdb[owners[e.address]].receivedAt) then
                        claims[e.address],owners[e.address]=e,origin
                    end
                end
            end
        end
        cache={first=first,owners=owners}
        return cache
    end

    function routing.getEndpointOwner(destination)
        if routing.isLocalEndpoint(destination) then return address end
        return routes().owners[destination]
    end

    function routing.getNextHop(destination)
        if destination==address then return address,"local" end
        if routing.isLocalEndpoint(destination) then return destination,"endpoint" end
        local r=routes()
        local hop=r.first[r.owners[destination] or destination]
        if hop then return hop,"tower" end
        return nil,"Unreachable or unknown destination"
    end

    function routing.getNeighbours()
        routing.prune()
        return sortedValues(neighbours, "address")
    end

    function routing.getLocalEndpoints()
        routing.prune()
        return sortedValues(localEndpoints, "address")
    end

    function routing.getTopology()
        routing.prune()
        return sortedValues(lsdb, "origin")
    end

    function routing.getKnownDestinations()
        routing.prune()

        local result = {}
        local seen = {}

        local function add(destination, owner, kind)
            if destination and destination ~= "" and not seen[destination] then
                seen[destination] = true
                table.insert(result, {
                    destination = destination,
                    owner = owner,
                    kind = kind
                })
            end
        end

        add(address, address, "TOWER")

        for neighbourAddress in pairs(neighbours) do
            add(neighbourAddress, neighbourAddress, "TOWER")
        end

        for endpointAddress in pairs(localEndpoints) do
            add(endpointAddress, address, "ENDPOINT")
        end

        for origin, record in pairs(lsdb) do
            add(origin, origin, "TOWER")

            for _, endpoint in ipairs(record.endpoints or {}) do
                add(endpoint.address, origin, endpoint.type or "ENDPOINT")
            end
        end

        table.sort(result, function(left, right)
            return tostring(left.destination) < tostring(right.destination)
        end)

        return result
    end

    function routing.getSummary()
        routing.prune()

        return {
            neighbours = countMap(neighbours),
            localEndpoints = countMap(localEndpoints),
            topologyEntries = countMap(lsdb),
            knownDestinations = countMap(routes().first) + countMap(routes().owners) + countMap(localEndpoints)
        }
    end

    return routing
end

return module