// Rendered by atlas.cjs in Chrome. Coordinates match UI.offer at 1920 × 1080.
module.exports = function offerCard(language) {
    const ru = language === 'ru';
    const layers = {};
    const ink = '#161618', gray = '#f1f1f3';
    function layer(name, w, h, draw) {
        const c = document.createElement('canvas');
        c.width = 2*w;
        c.height = 2*h;
        const ctx = c.getContext('2d');
        ctx.scale(2, 2);
        function box(x, y, width, height, radius, color, outline = false) {
            ctx.beginPath();
            ctx.roundRect(x, y, width, height, radius);
            if (outline) {
                ctx.strokeStyle = color;
                ctx.lineWidth = 1.5;
                ctx.stroke();
            } else {
                ctx.fillStyle = color;
                ctx.fill();
            }
        }
        function text(value, x, y, size, color, width) {
            ctx.font = '600 ' + size + 'px "Segoe UI"';
            ctx.textAlign = 'center';
            ctx.textBaseline = 'middle';
            ctx.fillStyle = color;
            ctx.fillText(value, x, y, width);
        }
        draw(box, text);
        layers['hud_' + name + '.png'] = c.toDataURL();
    }
    layer('card', 392, 236, (box, text) => {
        box(0, 0, 392, 236, 26, 'white');
        box(18, 71, 356, 1, 0, '#e8e8ea');
        for (const [i, label] of [ru ? 'А' : 'A', ru ? 'Б' : 'B'].entries()) {
            box(18, 87+36*i, 25, 25, 13, i ? '#252528' : '#ffda00');
            text(label, 30.5, 100+36*i, 16, i ? 'white' : ink, 19);
        }
        box(18, 168, 149, 52, 16, gray);
        box(176, 168, 198, 52, 16, '#096c49');
    });
    layer('fill', 198, 52, box => box(0, 0, 198, 52, 16, '#008957'));
    layer('pickup', 94, 30, (_, text) =>
        text(ru ? 'До подачи' : 'Pickup', ru ? 47 : 64, 15, 19, '#1268b5', 92));
    // Same slots and cell aspect ratio as digits.png, with localized units.
    layer('distance', 17*32, 48, (_, text) => {
        const glyphs = ru ? '0123456789$.,кмс~' : '0123456789$.,kms~';
        [...glyphs].forEach((ch, i) => text(ch, i*32+16, 24, 36, '#1268b5', 29));
    });
    for (const [id, label] of [['comfort', ru ? 'Комфорт' : 'Comfort'], ['eco', ru ? 'Эконом' : 'Economy']]) {
        layer(id, 96, 32, (box, text) => {
            box(0, 0, 96, 32, 16, gray);
            text(label, 48, 16, 16, ink, 82);
        });
    }
    for (const [id, skip, accept] of [['kb','Del','Enter'], ['xbox','X','A'], ['ps','□','×']]) {
        layer(id, 356, 52, (box, text) => {
            function action(x, width, key, label, size, color) {
                const keyWidth = id === 'kb' ? (key === 'Del' ? 32 : 46) : 24;
                const labelWidth = Math.min(width-keyWidth-7, ru ? 102 : 66);
                const left = x + (width-keyWidth-7-labelWidth)/2;
                box(left+0.75, 14.75, keyWidth-1.5, 22.5, 6, color, true);
                text(key, left+keyWidth/2, 26, id==='ps' ? 21 : 15, color, keyWidth-5);
                text(label, left+keyWidth+7+labelWidth/2, 26, size, color, labelWidth);
            }
            action(5, 139, skip, ru ? 'Пропустить' : 'Skip', 17, ink);
            action(164, 140, accept, ru ? 'Принять' : 'Accept', 20, 'white');
        });
    }
    return layers;
};
