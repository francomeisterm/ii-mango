pragma ComponentBehavior: Bound
pragma Singleton
import qs.modules.common
import qs.modules.common.utils
import qs.modules.common.functions
import qs.modules.common.widgets
import qs.services
import QtQuick
import QtQuick.Controls
import Qt.labs.synchronizer
import Quickshell

Singleton {
    id: root

    enum Action {
        Copy,
        Edit,
        Search,
        CharRecognition,
        Record,
        RecordWithSound
    }

    property string imageSearchEngineBaseUrl: Config.options.search.imageSearch.imageSearchEngineBaseUrl
    // Upload host for the uploadbyurl-style engines (not Lens). uguu.se is gone (NXDOMAIN,
    // 2026-12); Litterbox keeps the file for 1 hour and answers with the bare URL.
    property string fileUploadApiEndpoint: "https://litterbox.catbox.moe/resources/internals/api.php"
    readonly property string lensSearchScriptPath: FileUtils.trimFileProtocol(`${Directories.scriptPath}/images/lens-search.sh`)

    function getCommand(x, y, width, height, screenshotPath, action, saveDir = "") {
        // Set command for action
        const rx = Math.round(x);
        const ry = Math.round(y);
        const rw = Math.round(width);
        const rh = Math.round(height);
        const cropBase = `magick ${StringUtils.shellSingleQuoteEscape(screenshotPath)} `
            + `-crop ${rw}x${rh}+${rx}+${ry} +repage`
        const cropToStdout = `${cropBase} -`
        const cropInPlace = `${cropBase} '${StringUtils.shellSingleQuoteEscape(screenshotPath)}'`
        const cleanup = `rm '${StringUtils.shellSingleQuoteEscape(screenshotPath)}'`
        const slurpRegion = `${rx},${ry} ${rw}x${rh}`
        const uploadAndGetUrl = (filePath) => {
            return `curl -sSf -m 30 -F reqtype=fileupload -F time=1h -F fileToUpload=@'${StringUtils.shellSingleQuoteEscape(filePath)}' ${root.fileUploadApiEndpoint}`
        }
        const annotationCommand = `${Config.options.regionSelector.annotation.useSatty ? "satty" : "swappy"} -f -`;
        switch (action) {
            case ScreenshotAction.Action.Copy:
                if (saveDir === "") {
                    // not saving the screenshot, just copy to clipboard
                    return ["bash", "-c", `${cropToStdout} | wl-copy && ${cleanup}`]
                    break;
                }
                return [
                    "bash", "-c",
                    `mkdir -p '${StringUtils.shellSingleQuoteEscape(saveDir)}' && \
                    saveFileName="screenshot-$(date '+%Y-%m-%d_%H.%M.%S').png" && \
                    savePath="${saveDir}/$saveFileName" && \
                    ${cropToStdout} | tee >(wl-copy) > "$savePath" && \
                    ${cleanup}`
                ]

                break;
            case ScreenshotAction.Action.Edit:
                return ["bash", "-c", `${cropToStdout} | ${annotationCommand} && ${cleanup}`]
                break;
            case ScreenshotAction.Action.Search:
                if (root.imageSearchEngineBaseUrl.includes("lens.google.com")) {
                    // uguu.se, the upload host for uploadbyurl, is gone (NXDOMAIN, 2026-12), so
                    // Lens opened with no image. lens-search.sh has the browser post the crop to
                    // Lens itself (a curl upload opens without the picture); no third-party host
                    // sees the image. The crop is passed by path and deleted right after.
                    const lensScript = StringUtils.shellSingleQuoteEscape(root.lensSearchScriptPath)
                    return ["bash", "-c", `${cropInPlace} && bash '${lensScript}' '${StringUtils.shellSingleQuoteEscape(screenshotPath)}' `
                        + `|| notify-send -a 'Google Lens' 'Image search failed' 'Could not prepare the screenshot for Google Lens'; `
                        + `${cleanup}`]
                }
                // Bash variables are written $url, not ${url}: this is a JS template literal.
                return ["bash", "-c", `${cropInPlace} && url=$(${uploadAndGetUrl(screenshotPath)}) && [[ $url == https://* ]] `
                    + `&& xdg-open "${root.imageSearchEngineBaseUrl}$(jq -rn --arg u "$url" '$u|@uri')" `
                    + `|| notify-send -a 'Image search' 'Image search failed' 'Could not upload the screenshot'; `
                    + `${cleanup}`]
                break;
            case ScreenshotAction.Action.CharRecognition:
                // Upstream copied silently, even when nothing was recognized. Now: copy only real
                // text and say so; the preview is markup-escaped (ii renders bodies as rich text).
                return ["bash", "-c", `${cropInPlace} && text=$(tesseract '${StringUtils.shellSingleQuoteEscape(screenshotPath)}' stdout -l $(tesseract --list-langs | awk 'NR>1{print $1}' | tr '\\n' '+' | sed 's/\\+$/\\n/') 2>/dev/null); `
                    + `if [[ $text =~ [^[:space:]] ]]; then printf '%s' "$text" | wl-copy && `
                    + `notify-send -a 'Text extractor' -i edit-copy 'Text copied' "$(printf '%s' "$text" | head -c 400 | sed 's/&/\\&amp;/g; s/</\\&lt;/g; s/>/\\&gt;/g')"; `
                    + `else notify-send -a 'Text extractor' 'No text found' 'Nothing readable in the selected region'; fi; `
                    + `${cleanup}`]
                break;
            case ScreenshotAction.Action.Record:
                return ["bash", "-c", `${Directories.recordScriptPath} --region '${slurpRegion}'`]
                break;
            case ScreenshotAction.Action.RecordWithSound:
                return ["bash", "-c", `${Directories.recordScriptPath} --region '${slurpRegion}' --sound`]
                break;
            default:
                console.warn("[Region Selector] Unknown snip action, skipping snip.");
                return;
        }
    }
}
