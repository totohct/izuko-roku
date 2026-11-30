sub init()
    m.poolSize = 18
    m.lanes = 6
    m.pool = []
    m.active = []
    m.nextIdx = 0
    m.lastPos = 0.0
    m.laneReadyAt = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]

    for i = 0 to m.poolSize - 1
        lbl = CreateObject("roSGNode", "Label")
        lbl.font = "font:MediumBoldSystemFont"
        lbl.visible = false
        lbl.color = "0xFFFFFFFF"
        lbl.translation = [1940, 60]
        m.top.appendChild(lbl)
        m.pool.Push({
            node: lbl
            inUse: false
            x: 1940.0
            speed: 280.0
            lane: i mod m.lanes
        })
    end for

    m.animTimer = m.top.findNode("animTimer")
    m.animTimer.observeField("fire", "onTick")
end sub

sub onCommentsChanged()
    resetPool()
    m.nextIdx = 0
    m.lastPos = 0.0
    if m.top.enabled and not m.top.paused then
        m.animTimer.control = "start"
    end if
end sub

sub onEnabledChanged()
    if m.top.enabled then
        m.top.visible = true
        if not m.top.paused then m.animTimer.control = "start"
    else
        m.top.visible = false
        m.animTimer.control = "stop"
        resetPool()
    end if
end sub

sub onPausedChanged()
    if m.top.paused then
        m.animTimer.control = "stop"
    else if m.top.enabled then
        m.animTimer.control = "start"
    end if
end sub

sub resetPool()
    for each slot in m.pool
        slot.inUse = false
        slot.node.visible = false
        slot.x = 1940.0
    end for
    m.laneReadyAt = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
end sub

sub onPositionChanged()
    if not m.top.enabled then return
    comments = m.top.comments
    if comments = invalid or comments.Count() = 0 then return

    curPos = m.top.position
    if curPos < m.lastPos - 2.0 or curPos > m.lastPos + 4.0 then
        ' User seeked: reposition nextIdx
        resetPool()
        m.nextIdx = 0
        while m.nextIdx < comments.Count() and comments[m.nextIdx].time < curPos - 0.5
            m.nextIdx = m.nextIdx + 1
        end while
    end if
    m.lastPos = curPos

    spawned = 0
    while m.nextIdx < comments.Count() and spawned < 4
        c = comments[m.nextIdx]
        if c.time > curPos + 0.25 then exit while
        if c.time >= curPos - 1.0 then
            SpawnComment(c, curPos)
            spawned = spawned + 1
        end if
        m.nextIdx = m.nextIdx + 1
    end while
end sub

sub SpawnComment(c as Object, curPos as Float)
    chosen = invalid
    for each slot in m.pool
        if not slot.inUse then
            chosen = slot
            exit for
        end if
    end for
    if chosen = invalid then return

    lane = 0
    bestReady = m.laneReadyAt[0]
    for i = 1 to m.lanes - 1
        if m.laneReadyAt[i] < bestReady then
            bestReady = m.laneReadyAt[i]
            lane = i
        end if
    end for
    if bestReady > curPos + 0.5 then return

    txt = c.text
    if Len(txt) > 48 then txt = Left(txt, 48)
    chosen.inUse = true
    chosen.lane = lane
    chosen.x = 1930.0
    chosen.speed = 250.0 + (Len(txt) * 4.5)
    chosen.node.text = txt
    chosen.node.color = c.color
    chosen.node.translation = [1930, 56 + lane * 52]
    chosen.node.visible = true

    estWidth = Len(txt) * 24.0 + 100.0
    m.laneReadyAt[lane] = curPos + (estWidth / chosen.speed)
end sub

sub onTick()
    if m.top.paused or not m.top.enabled then return
    dt = 0.033
    for each slot in m.pool
        if slot.inUse then
            slot.x = slot.x - (slot.speed * dt)
            if slot.x < -1200.0 then
                slot.inUse = false
                slot.node.visible = false
            else
                slot.node.translation = [Int(slot.x), 56 + slot.lane * 52]
            end if
        end if
    end for
end sub
