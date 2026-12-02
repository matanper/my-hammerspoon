local this = {}
this.logger = hs.logger.new('app-switcher','info')
this.lastApp = nil
this.lastWindowId = nil

-- Alert function
this.alert = function(message)
    style = {
        strokeColor = {white = 1, alpha = 0},
        fillColor = {white = 0.05, alpha = 0.75},
        radius = 10
    }
    hs.alert.closeAll(0)
    hs.alert.show(message, style, 3)
end

-- Move to given window and center mouse on it
this.moveToWindow = function(win)
    win:focus()
    center = hs.geometry.rectMidPoint(win:frame())
    hs.mouse.absolutePosition(center)
    this.lastWindowId = win:id()
end

this.cycleWindows = function(appWindows)
    local idToWindow = {}
    local idsList = {}
    local nextWindow = nil
    for _, win in pairs(appWindows) do
        idToWindow[win:id()] = win
        table.insert(idsList, win:id())
    end
    table.sort(idsList)

    local lastWindow = idToWindow[this.lastWindowId]
    -- Last window no longer exists, maybe closed. Then just open first window from the list
    if lastWindow == nil then
        this.logger:i('Last window not found opens random window')
        nextWindow = appWindows[1]
    -- Last window exists
    else
        -- If not focused then focus on it
        if hs.window.focusedWindow() ~= lastWindow then
            this.logger:i('Last window not focused, focus on it')
            nextWindow = lastWindow
        -- Find next window in order
        else
            -- Find the index of the last window
            local idIndex = 1
            for index, winid in ipairs(idsList) do
                if winid == this.lastWindowId then
                    idIndex = index
                    break
                end
            end

            -- Get next index in cyclic way
            this.logger:i('Switch to next window')
            nextIndex = (idIndex % #idsList) + 1
            nextWindow = idToWindow[idsList[nextIndex]]
        end
    end

    this.moveToWindow(nextWindow)
end

this.openApp = function(appName, launchName)
    local name = launchName or appName
    this.logger:i('Launch ' .. name)
    this.alert('Launch ' .. name)
    local task = hs.task.new('/usr/bin/open', function(exitCode, _, stderr)
        if exitCode ~= 0 then
            this.logger:e('Could not launch ' .. name .. ': ' .. stderr)
            this.alert('Could not launch ' .. name)
        end
    end, {'-a', name})
    if not (task and task:start()) then
        this.alert('Could not launch ' .. name)
    end
end

this.handleApps = function(appNames, launchName)
    -- Collect all standard windows from every app in the group
    local allWindows = {}
    for _, appName in ipairs(appNames) do
        local app = hs.application.find(appName, true)
        if app ~= nil then
            for _, win in ipairs(app:allWindows()) do
                if win:isStandard() then
                    table.insert(allWindows, win)
                end
            end
        end
    end

    local groupKey = table.concat(appNames, ",")
    if #allWindows == 0 then
        this.openApp(appNames[1], launchName)
    elseif this.lastApp == groupKey then
        this.logger:i('Cycle ' .. groupKey)
        this.cycleWindows(allWindows)
    else
        this.logger:i('Move to ' .. groupKey)
        this.moveToWindow(allWindows[1])
    end

    this.lastApp = groupKey
end


-- Init of application map
this.init = function(switcherMap, windowLaunchMap, hyperKey)
    hs.application.enableSpotlightForNameSearches(true)
    -- set up the binding for each key combo
    for key, appNames in pairs(switcherMap) do
        if type(appNames) == "string" then
            appNames = {appNames}
        end
        hyperKey:bind({}, key, function()
            this.handleApps(appNames, windowLaunchMap[key])
        end)
    end
end

return this
