-- MCNet routed wireless network service
-- Version 0.8.0
--
-- Endpoints never send application data directly to another endpoint.
-- They register with a tower and send all DATA/ACK frames through it.
-- Towers discover neighbours, flood link-state advertisements, calculate
-- routes, and wait for convergence when a route is unknown.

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

local function copyTable(source)
    local result = {}

    for key, value in pairs(source or {}) do
        result[key] = value
    end

    return result
end

function module.new(options)
    options = options or {}

    local packetLibrary = options.packetLibrary
    local frameLibrary = options.frameLibrary
    local routingLibrary = options.routingLibrary
    local modemDriver = options.modemDriver
    local config = options.config or {}
    local device = options.device or {
        address = "UNKNOWN",
        type = "UNKNOWN",
        region = "UNKNOWN",
        friendlyName = "",
        systemName = ""
    }

    if not packetLibrary
        or not frameLibrary
        or not routingLibrary
        or not modemDriver then
        error("Network service dependencies are incomplete", 0)
    end

    local network = {}
    local running = false
    local role = device.type == "TOWER" and "ROUTER" or "ENDPOINT"
    local routing = routingLibrary.new(device.address, config)
    local handlers = {}
    local deliveryHandlers = {}
    local pending = {}
    local seenFrames = {}
    local deliveredPackets = {}
    local towerCandidates = {}
    local selectedTower = nil
    local modemReady = false
    local lastModemAttempt = -1000
    local lastBeacon = -1000
    local lastRegistration = -1000
    local lastLSA = -1000
    local lsaSequence = 0
    local bootId =
        tostring(device.address or "UNKNOWN")
        .. "-"
        .. tostring(os.getComputerID())
        .. "-"
        .. tostring(math.random(100000, 999999))

    local generation, attachment = 0, nil
    local announced, due, phase = -1, nil, 0
    local periodic = config.stagger and (now()+config.lsaInterval+os.getComputerID()%math.max(1,math.floor(config.lsaInterval/2))) or now()
    if config.stagger then
        phase = os.getComputerID() % math.max(1,math.floor(config.beaconInterval))
        lastBeacon = now() - config.beaconInterval + phase
        lastLSA = now() - config.lsaInterval + phase + 2
    end
    local counters = {
        modemEvents=0, duplicates=0, highWater=0, unreachable=0, ticks=0, lsas=0,
        framesSent = 0,
        framesReceived = 0,
        framesForwarded = 0,
        framesDropped = 0,
        packetsDelivered = 0,
        acknowledgements = 0,
        retries = 0
    }

    local function configured()
        return device
            and device.address
            and device.address ~= ""
            and device.address ~= "UNKNOWN"
    end

    local function isTower()
        return role == "ROUTER"
    end

    -- Fixed rings bound memory and make expiry proportional to traffic leaving the window.
    local rings = {[seenFrames]={}, [deliveredPackets]={}}
    local function remember(map,id)
        local ring=rings[map]
        local slot=(ring.next or 0)%2048+1
        local old=ring[slot]
        if old and map[old.id]==old.expires then map[old.id]=nil end
        local expires=now()+config.seenTimeout
        ring[slot],ring.next={id=id,expires=expires},slot
        map[id]=expires
    end

    local function ensureModem(force)
        if config.enabled == false then
            modemReady = false
            return false, "Network is disabled"
        end

        if modemReady and not force then
            return true
        end

        if not force and now() - lastModemAttempt < 3 then
            return false, "Waiting before modem retry"
        end

        lastModemAttempt = now()

        local found, reason = modemDriver.detect(force == true)

        if not found then
            modemReady = false
            return false, reason
        end

        local opened, openReason = modemDriver.open(config.channel)

        if not opened then
            modemReady = false
            return false, openReason
        end

        modemReady = true
        return true
    end

    local function sendRaw(frame)
        local valid, reason = frameLibrary.validate(frame)

        if not valid then
            counters.framesDropped = counters.framesDropped + 1
            return false, reason
        end

        local ready, modemReason = ensureModem(false)

        if not ready then
            return false, modemReason
        end

        local sent, sendReason =
            modemDriver.send(
                config.channel,
                config.channel,
                frame
            )

        if sent then
            counters.framesSent = counters.framesSent + 1
            return true
        end

        modemReady = false
        return false, sendReason
    end

    local function notifyDelivery(packetId, status, reason)
        for _, handler in ipairs(deliveryHandlers) do
            pcall(handler, packetId, status, reason)
        end

        if os.queueEvent then
            os.queueEvent(
                "mcnet_delivery",
                packetId,
                status,
                reason
            )
        end
    end

    local function selectTower()
        if isTower() then
            selectedTower = nil
            return nil
        end

        local currentTime = now()
        local expiredTowers = {}

        -- Collect expired entries first; deleting during pairs() breaks Lua 5.1.
        for address, candidate in pairs(towerCandidates) do
            if currentTime - (candidate.lastSeen or 0) > config.towerTimeout then
                expiredTowers[#expiredTowers + 1] = address
            end
        end

        for _, address in ipairs(expiredTowers) do
            towerCandidates[address] = nil
        end

        local preferred = tostring(config.preferredTower or "")

        if preferred ~= "" and towerCandidates[preferred] then
            selectedTower = preferred
            return selectedTower
        end

        local bestAddress = nil
        local bestDistance = nil

        for address, candidate in pairs(towerCandidates) do
            local distance = tonumber(candidate.distance) or 0

            if not bestAddress
                or distance < bestDistance
                or (
                    distance == bestDistance
                    and address < bestAddress
                ) then
                bestAddress = address
                bestDistance = distance
            end
        end

        local incumbent=towerCandidates[selectedTower]
        if incumbent and bestAddress and bestDistance >= incumbent.distance*0.9 then return selectedTower end
        selectedTower = bestAddress
        return selectedTower
    end

    local function chooseNextHop(destination)
        if isTower() then
            local nextHop = routing.getNextHop(destination)

            if nextHop then
                return nextHop
            end

            counters.unreachable=counters.unreachable+1
            return nil
        end

        return selectTower()
    end

    local function makeRoutedFrame(kind, destination, payload, ttl)
        local nextHop = chooseNextHop(destination)

        if not nextHop then
            return nil, isTower() and "Unreachable destination" or "No tower is available"
        end

        return frameLibrary.new(kind, {
            origin = device.address,
            destination = destination,
            previousHop = device.address,
            nextHop = nextHop,
            ttl = ttl or config.frameTTL,
            payload = payload
        })
    end

    local function dispatchPacket(packet, metadata)
        local serviceHandlers = handlers[packet.service] or {}

        for _, handler in ipairs(serviceHandlers) do
            local completed, accepted = pcall(handler, packet, metadata)

            if not completed or accepted == false then
                counters.framesDropped = counters.framesDropped + 1
                return false
            end
        end

        if #serviceHandlers==0 then return false end
        counters.packetsDelivered = counters.packetsDelivered + 1

        if os.queueEvent then
            os.queueEvent(
                "mcnet_packet",
                packet.service,
                packet.type,
                packet.id
            )
        end
    end

    local function forwardFrame(frame)
        if frame.ttl <= 0 then
            counters.framesDropped = counters.framesDropped + 1
            return false, "TTL expired"
        end

        local forwarded = frameLibrary.copy(frame)
        local decremented = frameLibrary.decrementTTL(forwarded)

        if not decremented then
            counters.framesDropped = counters.framesDropped + 1
            return false, "TTL expired"
        end

        forwarded.previousHop = device.address

        local nextHop = routing.getNextHop(forwarded.destination)

        if nextHop then
            forwarded.nextHop = nextHop
        else
            counters.unreachable=counters.unreachable+1
            counters.framesDropped=counters.framesDropped+1
            return false,"No route"
        end

        local sent, reason = sendRaw(forwarded)

        if sent then
            counters.framesForwarded = counters.framesForwarded + 1
        else
            counters.framesDropped = counters.framesDropped + 1
        end

        return sent, reason
    end

    local function sendAcknowledgement(packet)
        if not packet or not packet.source or packet.source == "BROADCAST" then
            return false
        end

        local acknowledgement, reason =
            makeRoutedFrame(
                "ACK",
                packet.source,
                {
                    ackId = packet.id
                },
                config.frameTTL
            )

        if not acknowledgement then
            return false, reason
        end

        remember(seenFrames,acknowledgement.id)

        return sendRaw(acknowledgement)
    end

    local function deliverData(frame, distance)
        local packet = frame.payload
        local valid, reason = packetLibrary.validate(packet)

        if not valid then
            counters.framesDropped = counters.framesDropped + 1
            return false, reason
        end

        if packet.source~=frame.origin or packet.destination~=device.address then return false end
        if (deliveredPackets[packet.id] or -1)>now() then
            counters.duplicates=counters.duplicates+1
            sendAcknowledgement(packet)
            return true, "duplicate"
        end

        if dispatchPacket(packet, {
            previousHop=frame.previousHop, distance=distance, frameId=frame.id
        })==false then return false end
        remember(deliveredPackets,packet.id)
        sendAcknowledgement(packet)
        return true
    end

    local function deliverAcknowledgement(frame)
        local payload = frame.payload

        if type(payload) ~= "table" or not payload.ackId then
            counters.framesDropped = counters.framesDropped + 1
            return false, "ACK payload is invalid"
        end

        local packetId = tostring(payload.ackId)
        local item = pending[packetId]

        if item and frame.origin==item.packet.destination then
            pending[packetId] = nil
            counters.acknowledgements = counters.acknowledgements + 1
            notifyDelivery(packetId, "DELIVERED")
        end

        return true
    end

    local function processBeacon(frame, distance)
        if frame.origin == device.address then
            return
        end

        local metadata =
            type(frame.payload) == "table"
            and frame.payload
            or {}

        if isTower() then
            routing.updateNeighbour(
                frame.origin,
                distance,
                metadata
            )
            return
        end

        towerCandidates[frame.origin] = {
            address = frame.origin,
            distance = tonumber(distance) or 0,
            lastSeen = now(),
            region = metadata.region,
            friendlyName = metadata.friendlyName,
            systemName = metadata.systemName
        }

        selectTower()
    end

    local function processRegistration(frame, distance)
        if not isTower() or frame.nextHop ~= device.address then
            return
        end

        local metadata =
            type(frame.payload) == "table"
            and frame.payload
            or {}

        routing.registerEndpoint(
            frame.origin,
            distance,
            metadata
        )
    end

    local function processLSA(frame)
        if not isTower() or type(frame.payload)~="table" or frame.payload.origin~=frame.origin then
            return
        end

        local accepted =
            routing.acceptLSA(frame.payload)

        if not accepted then
            return
        end

        if frame.ttl <= 0 then
            return
        end

        local forwarded = frameLibrary.copy(frame)
        local decremented = frameLibrary.decrementTTL(forwarded)

        if not decremented then
            return
        end

        forwarded.previousHop = device.address
        forwarded.nextHop = "TOWERS"

        if sendRaw(forwarded) then
            counters.framesForwarded = counters.framesForwarded + 1
        end
    end

    local function endpointMayAccept(frame)
        if isTower() then
            return true
        end

        if not selectedTower then
            return false
        end

        return frame.previousHop == selectedTower
    end

    local function processRoutedFrame(frame, distance)
        if not endpointMayAccept(frame) then
            return
        end

        if frame.destination == device.address then
            if frame.kind == "DATA" then
                deliverData(frame, distance)
            elseif frame.kind == "ACK" then
                deliverAcknowledgement(frame)
            end

            return
        end

        if isTower() then
            forwardFrame(frame)
        end
    end

    local function processFrame(frame, distance)
        counters.modemEvents=counters.modemEvents+1
        local valid = frameLibrary.validate(frame)

        if not valid then
            return
        end

        if not configured() then
            return
        end

        if not frameLibrary.isForHop(
            frame,
            device.address,
            isTower()
        ) then
            return
        end

        counters.framesReceived = counters.framesReceived + 1

        if frame.kind == "BEACON" then
            processBeacon(frame, distance)
            return
        end

        if frame.kind == "REGISTER" then
            processRegistration(frame, distance)
            return
        end

        if (seenFrames[frame.id] or -1)>now() then
            counters.duplicates=counters.duplicates+1
            return
        end

        remember(seenFrames,frame.id)

        if frame.kind == "LSA" then
            processLSA(frame)
            return
        end

        if frame.kind == "DATA" or frame.kind == "ACK" then
            processRoutedFrame(frame, distance)
        end
    end

    local function sendBeacon()
        if not isTower() or not configured() then
            return
        end

        local frame = frameLibrary.new("BEACON", {
            origin = device.address,
            destination = "*",
            previousHop = device.address,
            nextHop = "*",
            ttl = 1,
            payload = {
                type = device.type,
                region = device.region,
                friendlyName = device.friendlyName,
                systemName = device.systemName,
                bootId = bootId
            }
        })

        sendRaw(frame)
    end

    local function sendRegistration()
        if isTower() or not configured() then
            return
        end

        local tower = selectTower()

        if not tower then
            return
        end

        local frame = frameLibrary.new("REGISTER", {
            origin = device.address,
            destination = tower,
            previousHop = device.address,
            nextHop = tower,
            ttl = 2,
            payload = {
                session = bootId, generation = generation,
                type = device.type,
                region = device.region,
                friendlyName = device.friendlyName,
                systemName = device.systemName
            }
        })

        sendRaw(frame)
    end

    local function sendLSA()
        if not isTower() or not configured() then
            return
        end

        counters.lsas=counters.lsas+1
        lsaSequence = lsaSequence + 1

        local payload =
            routing.createLSA(
                bootId,
                lsaSequence,
                device
            )

        local frame = frameLibrary.new("LSA", {
            origin = device.address,
            destination = "TOWERS",
            previousHop = device.address,
            nextHop = "TOWERS",
            ttl = config.frameTTL,
            payload = payload
        })

        remember(seenFrames,frame.id)

        sendRaw(frame)
    end

    local function transmitPending(item)
        item.nextTry = now()+math.min(16,config.ackTimeout * 2^math.min(2,item.attempts)) + math.random()*0.8
        local frame, reason =
            makeRoutedFrame(
                "DATA",
                item.packet.destination,
                item.packet,
                item.packet.ttl or config.frameTTL
            )

        if not frame then
            item.status = "QUEUED"
            item.reason = reason
            return false, reason
        end

        remember(seenFrames,frame.id)

        local sent, sendReason = sendRaw(frame)

        if sent then
            item.attempts = item.attempts + 1
            item.lastAttempt = now()
            item.status = "SENT"
            item.reason = nil

            if item.attempts > 1 then
                counters.retries = counters.retries + 1
            end

            notifyDelivery(
                item.packet.id,
                item.attempts > 1 and "RETRYING" or "SENT"
            )

            return true
        end

        item.status = "QUEUED"
        item.reason = sendReason
        return false, sendReason
    end

    local function maintainPending()
        local currentTime = now()
        local failedItems = {}

        local ready={}
        for packetId,item in pairs(pending) do
            if currentTime-item.queuedAt>=60 or (item.nextTry<=currentTime and item.attempts>=config.maxRetries) then
                failedItems[#failedItems+1]={packetId=packetId, reason=item.reason or "Delivery timed out"}
            elseif item.nextTry<=currentTime then
                ready[#ready+1]=item
            end
        end
        table.sort(ready,function(a,b)
            local function score(item)
                return item.packet.priority + math.floor((currentTime-item.nextTry)/2)
            end
            return score(a)>score(b)
        end)
        for i=1,math.min(#ready,12) do transmitPending(ready[i]) end

        -- Remove failed packets after the pairs() traversal has finished.
        for _, failed in ipairs(failedItems) do
            pending[failed.packetId] = nil
            notifyDelivery(failed.packetId, "FAILED", failed.reason)
        end
    end

    function network.on(service, handler)
        service = string.upper(tostring(service or ""))

        if service == "" or type(handler) ~= "function" then
            return false
        end

        handlers[service] = handlers[service] or {}
        table.insert(handlers[service], handler)
        return true
    end

    function network.onDelivery(handler)
        if type(handler) ~= "function" then
            return false
        end

        table.insert(deliveryHandlers, handler)
        return true
    end

    function network.send(destination, service, packetType, payload, optionsValue)
        optionsValue = optionsValue or {}

        if not configured() then
            return false, "This device is not configured"
        end

        destination = string.upper(tostring(destination or ""))

        if destination == "" or destination == "UNKNOWN" then
            return false, "Destination is invalid"
        end

        local depth=countMap(pending)
        if depth>=128 or (depth>=112 and (optionsValue.priority or 0)<8) then
            return false,"Outbound queue full"
        end
        counters.highWater=math.max(counters.highWater,depth+1)
        local packet = packetLibrary.new({
            source = device.address,
            destination = destination,
            service = string.upper(tostring(service or "SYSTEM")),
            type = string.upper(tostring(packetType or "MESSAGE")),
            priority = optionsValue.priority or 0,
            ttl = optionsValue.ttl or config.frameTTL,
            payload = payload
        })

        pending[packet.id] = {
            packet = packet,
            queuedAt = now(), nextTry = now(),
            attempts = 0,
            lastAttempt = 0,
            status = "QUEUED"
        }

        if depth<8 or packet.priority>=8 then transmitPending(pending[packet.id]) end
        return true, packet.id
    end

    function network.tick()
        ensureModem(false)
        routing.prune()
        counters.ticks=counters.ticks+1

        if isTower() then
            if now() - lastBeacon >= config.beaconInterval then
                lastBeacon = now()
                sendBeacon()
            end

            if routing.revision()~=announced and not due then
                due=now()+2+(config.stagger and phase%4 or 0)
            end
            local refresh=now()>=periodic
            if refresh then periodic=now()+config.lsaInterval end
            if (refresh and now()-lastLSA>=config.lsaInterval/2) or (due and now()>=due) then
                lastLSA,announced,due=now(),routing.revision(),nil
                sendLSA()
            end
        else
            local chosen=selectTower()
            if chosen~=attachment then
                attachment,generation,lastRegistration=chosen,generation+1,-1000
            end
            if now() - lastRegistration >= config.registrationInterval then
                lastRegistration = now()
                sendRegistration()
            end
        end

        maintainPending()
    end

    function network.handleEvent(event)
        if type(event) ~= "table" then
            return
        end

        if event[1] == "modem_message"
            and event[3] == config.channel then
            processFrame(event[5], event[6])
        elseif event[1] == "peripheral"
            or event[1] == "peripheral_detach" then
            modemReady = false
            ensureModem(true)
        end
    end

    function network.run()
        running = true
        ensureModem(true)
        network.tick()

        local timer =
            os.startTimer(config.tickInterval)

        while running do
            local event = {
                os.pullEvent()
            }

            if event[1] == "timer"
                and event[2] == timer then
                network.tick()
                timer =
                    os.startTimer(config.tickInterval)
            else
                network.handleEvent(event)
            end
        end
    end

    function network.stop()
        running = false
    end

    function network.setDevice(newDevice)
        device = copyTable(newDevice or device)
        role = device.type == "TOWER" and "ROUTER" or "ENDPOINT"
        routing.setAddress(device.address)
        towerCandidates = {}
        selectedTower = nil
        lsaSequence = 0
        bootId =
            tostring(device.address or "UNKNOWN")
            .. "-"
            .. tostring(os.getComputerID())
            .. "-"
            .. tostring(math.random(100000, 999999))
    end

    function network.getDevice()
        return copyTable(device)
    end

    function network.getStatus()
        local summary = routing.getSummary()
        counters.routeBuilds=routing.builds()

        return {
            enabled = config.enabled ~= false,
            configured = configured(),
            role = role,
            address = device.address,
            channel = config.channel,
            modemReady = modemReady,
            selectedTower = selectTower(),
            nearbyTowers = countMap(towerCandidates),
            neighbours = summary.neighbours,
            localEndpoints = summary.localEndpoints,
            topologyEntries = summary.topologyEntries,
            knownDestinations = summary.knownDestinations,
            pending = countMap(pending),
            counters = copyTable(counters)
        }
    end

    function network.getNearbyTowers()
        selectTower()

        local result = {}

        for _, candidate in pairs(towerCandidates) do
            table.insert(result, copyTable(candidate))
        end

        table.sort(result, function(left, right)
            local leftDistance = tonumber(left.distance) or 0
            local rightDistance = tonumber(right.distance) or 0

            if leftDistance == rightDistance then
                return tostring(left.address) < tostring(right.address)
            end

            return leftDistance < rightDistance
        end)

        return result
    end

    function network.getNeighbours()
        return routing.getNeighbours()
    end

    function network.getLocalEndpoints()
        return routing.getLocalEndpoints()
    end

    function network.getTopology()
        return routing.getTopology()
    end

    function network.getKnownDestinations()
        return routing.getKnownDestinations()
    end

    function network.getPending()
        local result = {}

        for packetId, item in pairs(pending) do
            table.insert(result, {
                id = packetId,
                destination = item.packet.destination,
                service = item.packet.service,
                type = item.packet.type,
                attempts = item.attempts,
                status = item.status,
                reason = item.reason
            })
        end

        table.sort(result, function(left, right)
            return tostring(left.id) < tostring(right.id)
        end)

        return result
    end

    function network.getConfig()
        return config
    end

    return network
end

return module