import QtQuick

Canvas {
    property bool monochrome: false
    onMonochromeChanged: requestPaint()

    implicitWidth: 20
    implicitHeight: 20
    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();
        ctx.scale(width / 24, height / 24);
        ctx.beginPath();
        ctx.moveTo(14, 2);
        ctx.bezierCurveTo(3, 2, -1, 16, 9, 21);
        ctx.bezierCurveTo(15, 24, 21, 20, 22, 15);
        ctx.bezierCurveTo(13, 18, 8, 8, 14, 2);
        ctx.closePath();
        if (monochrome) {
            ctx.fillStyle = "white";
        } else {
            const gold = ctx.createLinearGradient(0, 2, 6, 22);
            gold.addColorStop(0, "#fffffc");
            gold.addColorStop(0.53, "#fff7b5");
            gold.addColorStop(1, "#ffc653");
            ctx.fillStyle = gold;
        }
        ctx.fill();
        ctx.strokeStyle = "rgba(29,50,86,0.65)";
        ctx.lineWidth = 0.7;
        ctx.stroke();

        ctx.beginPath();
        ctx.moveTo(18, 2);
        ctx.quadraticCurveTo(18.4, 6.5, 22, 7);
        ctx.quadraticCurveTo(18.4, 7.5, 18, 12);
        ctx.quadraticCurveTo(17.6, 7.5, 14, 7);
        ctx.quadraticCurveTo(17.6, 6.5, 18, 2);
        ctx.fillStyle = "white";
        ctx.fill();
    }
}
