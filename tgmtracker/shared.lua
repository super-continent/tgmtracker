local shared = {}

function shared.format_time(frames)
    local minutes = frames // 3600
    local seconds = (frames // 60) % 60
    local hundredths = (frames % 60) * 100 // 60

    return string.format("%02d:%02d:%02d", minutes, seconds, hundredths)
end

function shared.append_csv(path, header, row)
    local file, err = io.open(path, "a")
    if not file then
        emu.print_error(err)
        return
    end

    if file:seek("end") == 0 then
        file:write(header, "\n")
    end

    file:write(table.concat(row, ", "), "\n")
    file:close()
end

return shared
