//
// extra ImGui tools
//

DragFloat3 :: (label: string, data: *[3]float) -> bool #expand { return DragFloat3(temp_c_string(label), data); }
DragFloat4 :: (label: string, data: *[4]float) -> bool #expand { return DragFloat4(temp_c_string(label), data); }

InputText :: (
    label: string,
    str: *string,
    flags: ImGui.InputTextFlags = 0,
    cb: InputTextCallback = null,
    cb_userdata: *void = null
) -> bool {
    flags |= .CallbackResize;
    flags |= .CallbackEdit;

    ud := InputTextCallbackUserData.{
        str = str,
        chain_cb = cb,
        chain_cb_userdata = cb_userdata,
    };

    c_str: *u8 = talloc(str.count+1);
    memset(c_str, 0, str.count+1);
    memcpy(c_str, str.data, str.count);
    return ImGui.InputText(temp_c_string(label), c_str, cast(u64)(str.count+1), flags, input_text_cb, *ud);
}

PushGroup :: (caller := #scope_caller) #expand {
    ImGui.BeginGroup();
    defer,scope(caller) ImGui.EndGroup();
}

PushPopFont :: (font: *ImGui.ImFont, font_size_base_unscaled: float = 0 /* zero means keep the base */, caller := #scope_caller) #expand {
    ImGui.PushFont(font, font_size_base_unscaled);
    defer,scope(caller) ImGui.PopFont();
}

PushPopID :: (id_str: string, caller := #scope_caller) #expand {
    ImGui.PushID(id_str);
    defer,scope(caller) ImGui.PopID();
}

PushPopID :: (id_ptr: *void, caller := #scope_caller) #expand {
    ImGui.PushID(id_ptr);
    defer,scope(caller) ImGui.PopID();
}

PushPopStyleColor :: (idx: ImGui.Col, col: ImGui.ImVec4, caller := #scope_caller) #expand {
    ImGui.PushStyleColor(idx, col);
    defer,scope(caller) ImGui.PopStyleColor();
}

PushPopStyleVar :: (idx: ImGui.StyleVar, var: ImGui.ImVec2, caller := #scope_caller) #expand {
    ImGui.PushStyleVar(idx, var);
    defer,scope(caller) ImGui.PopStyleVar();
}

PushPopStyleVar :: (idx: ImGui.StyleVar, var: float, caller := #scope_caller) #expand {
    ImGui.PushStyleVar(idx, var);
    defer,scope(caller) ImGui.PopStyleVar();
}

PushPopIndent :: (indent: float, caller := #scope_caller) #expand {
    ImGui.Indent(indent);
    defer,scope(caller) ImGui.Unindent(indent);
}

BeginEndTooltip :: (caller := #scope_caller) #expand {
    ImGui.BeginTooltip();
    defer,scope(caller) ImGui.EndTooltip();
}

PushPopTextWrapPos :: (size: float, caller := #scope_caller) #expand {
    ImGui.PushTextWrapPos(size);
    defer,scope(caller) ImGui.PopTextWrapPos();
}

BeginEnd_return :: (name: string, open: *bool, caller := #scope_caller) #expand {
    defer,scope(caller) ImGui.End();
    if !ImGui.Begin(name, open)
        return,invoker;
}

BeginEndMenu :: (name: string, code: Code) #expand {
    using ImGui;

    if BeginMenu(name) {
        defer EndMenu();
        #insert code;
    }
}


#scope_file

using ImGui :: #import "ImGui";
#import "Basic";

InputTextCallbackUserData :: struct {
    str: *string;
    chain_cb: ImGui.InputTextCallback;
    chain_cb_userdata: *void;
}

input_text_cb :: (data: *ImGui.InputTextCallbackData) -> s32 #c_call {
    push_context {
        using cb_userdata := cast(*InputTextCallbackUserData)data.UserData;

        if data.EventFlag == {
            case .CallbackResize;
                array_resize(cast(*[]u8)str, data.BufTextLen);
                c_str: *u8 = talloc(str.count+1);
                memset(c_str, 0, str.count+1);
                memcpy(c_str, str.data, str.count);
                data.Buf = c_str;
            case .CallbackEdit;
                reset_string(str);
                str.* = copy_string(to_string(data.Buf));
             case;
                print("Other callback %\n", data.EventFlag);
        }

        if chain_cb {
            data.UserData = chain_cb_userdata;
            return chain_cb(data);
        }
    }

    return 0;
}

reset_string :: (str: *string) {
    if str.count free(str.data);
    str.count = 0;
}
