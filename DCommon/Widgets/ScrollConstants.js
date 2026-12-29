.pragma library

const friction = 0.96;
const touchpadSpeed = 3.5;
const mouseWheelSpeed = 60;
const momentumRetention = 0.92;
const momentumDeltaFactor = 0.15;
const maxMomentumVelocity = 2500;
const minMomentumVelocity = 50;
const momentumStopThreshold = 5;
const velocitySampleWindowMs = 100;
const momentumTimeThreshold = 50;
const flickDeceleration = 1500;
// Touch flings peak higher than a wheel notch; the Flickable caps its own
// velocity here while DFlickable still damps momentum for trackpads separately.
const maximumFlickVelocity = 7000;
